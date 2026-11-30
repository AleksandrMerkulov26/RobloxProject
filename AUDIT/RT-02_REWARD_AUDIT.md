> [!WARNING]
> **HISTORICAL / PRE-PR #53/#54 AUDIT:** Основной аудит (разделы 1–12) выполнен на коммите `827abf2b` **до** влития PR #53 (`5dbe448`) и PR #54 (`59aa0f2`). Находки разделов 1–12 (включая `P2-02` и `P2-03`) **нельзя трактовать как текущие открытые дефекты без повторной проверки на `main` (`59aa0f2`)**. Актуальная дорожная карта — [`../ANTIGRAVITY_RELEASE_ROADMAP_V2.md`](../ANTIGRAVITY_RELEASE_ROADMAP_V2.md); статус `RT-02` в Studio остаётся `UNVERIFIED` до ручного прогона.

# RT-02 — Audit кооперативной системы наград NightRaid

**Проверенный коммит `main`:** `827abf2b112e583012148ea122cc614a06313916` (`827abf2b`)  
**Ветка аудита:** `chore/rc-phase8-9-audit`  
**Цель:** проверить корректность расчёта индивидуальных наград, командного бонуса, защиту от повторного начисления и надёжность сохранения в рамках сценария `RT-02` (`RELEASE_CANDIDATE_CHECKLIST.md`).

---

## 1. Executive Summary

- **Индивидуальность и серверный авторитет:** система наград полностью серверно-авторитетна. Каждый игрок имеет собственный инвентарь (`LootService.playerInventories[player]`) и собственный `leaderstats.Cash`. Общий командный баланс отсутствует; один игрок не может получить чужую награду.
- **Защита от дублирования:** клиентских `RemoteEvent` для запуска эвакуации или получения награды нет. Эвакуация обрабатывается исключительно серверным циклом в `RoundController.luau`, где флаг `inv.Escaped = true` выставляется синхронно до любых асинхронных вызовов (`SavePlayerData`). Повторное начисление награды за один рейд заблокировано.
- **Командный бонус:** при 2 живых участниках в момент эвакуации каждый эвакуировавшийся получает `+15%` поверх своей награды (с учётом личного `Streak`), округлённой вниз через `math.floor`.
- **Дефекты:** критических P0/P1-уязвимостей дублирования или потери наград не найдено. Выявлены **3 неблокирующих P2-замечания** (синхронный `SavePlayerData` внутри цикла эвакуации, подсчёт `alivePlayersCount` по `Players:GetPlayers()` вместо `raidParticipants`, и отсутствие unit-тестов для `CalculateCoopBonusPercent`).
- **Вердикт:** **`UNVERIFIED`** *(код подтверждён без P0/P1-дефектов, но для перевода `RT-02` в `PASS` требуется подтверждение в Studio, что оба клиента получили тост `TeamBonusNotice` и суммы совпали с их `inv.TotalValue` + `prevStreak` + `15%`)*.

---

## 2. Схема прохождения награды от эвакуации до сохранения

1. **Подбор лута (`LootService.luau:127-167`):** `ProximityPrompt.Triggered` на сервере проверяет фазу (`LootPhase`/`ExtractionPhase`), `not inv.Escaped`, отсутствие `Eliminated`/`Downed` и лимит веса (`LootLogic.CanAddItem`). После этого `isClaimed = true`, предмет добавляется в `playerInventories[player].Items`, а `inv.TotalValue` увеличивается на `lootData.Value` (предварительно масштабированный `NightEvents.ScaleLootValue` в `RoundController.luau:280`).
2. **Зона эвакуации (`RoundController.luau:370-408`):** каждые `0.25s` сервер проверяет `workspace:GetPartsInPart(zone, overlap)`. Для каждого живого, не элиминированного и не `Downed` игрока с `inv and not inv.Escaped` отсчитывается `5` секунд по `extractingPlayers[player]`.
3. **Фиксация эвакуации (`RoundController.luau:405-408`):** при `rem <= 0` сервер немедленно устанавливает `inv.Escaped = true`, очищает `extractingPlayers[player] = nil` и отправляет клиенту `Remotes.ExtractionProgress:FireClient(player, 0, true)`.
4. **Расчёт и начисление (`RoundController.luau:410-434`):**
   - Вычисляется `coopBonusPercent` (`CoopService.CalculateCoopBonusPercent(alivePlayersCount)`).
   - Вычисляется `streakPayout = LootLogic.ApplyStreakBonus(inv.TotalValue, prevStreak)`.
   - Вычисляется `payout = math.floor(streakPayout * (100 + coopBonusPercent) / 100)`.
   - Баланс обновляется на сервере: `cash.Value += payout` (что синхронно через `GetPropertyChangedSignal("Value")` обновляет `playerStats[player].Cash` в `DataService.luau:410-414`).
   - Обновляются `Raids` и `Streak` через `RaidProgression.ApplyOutcome(..., true)`.
5. **Трофеи, контракты и лидерборд (`RoundController.luau:436-486`):**
   - Разблокировка трофеев (`DataService.UnlockTrophy`).
   - Проверка ежедневных контрактов (`DataService.CheckAndCompleteContract` → дополнительно `cash.Value += targetContract.RewardCash` при выполнении).
   - Запись в лидерборд (`LeaderboardService.RecordPlayerCash` — в Studio пропускается из-за `isStudio`).
6. **Сохранение (`RoundController.luau:491-520`):** если `DataService.IsPersistenceAvailable(player)` истинно, вызывается `DataService.SavePlayerData(player)` (с до 3 попыток в `DataPersistenceLogic.ExecuteSaveWithRetry` и дополнительным фоновым `task.spawn` на 3 попытки при неудаче). В Studio без API Services (`playerSessionOnlyMode[player] == true`) сохранение в DataStore пропускается, а баланс остаётся в памяти на время сессии.
7. **Уведомления и возврат в убежище (`RoundController.luau:522-541`):** отправка `StreakBonusNotification`, `TeamBonusNotice`, `ShowRaidSummary` и телепорт персонажа в личное убежище (`PivotTo(getHideoutSpawnFn(player))`).

---

## 3. Формула индивидуальной награды

Индивидуальная награда зависит исключительно от личного инвентаря и личного `Streak` игрока (`RoundController.luau:414, 424-426`, `LootLogic.luau:187-195`):

$$\text{streakBonusPercent} = \min(\max(0, \lfloor \text{prevStreak} \rfloor) \times 10,\; 50)$$

$$\text{streakPayout} = \left\lfloor \frac{\text{inv.TotalValue} \times (100 + \text{streakBonusPercent})}{100} \right\rfloor$$

$$\text{payout} = \left\lfloor \frac{\text{streakPayout} \times (100 + \text{coopBonusPercent})}{100} \right\rfloor$$

- **Зависимость от личного лута:** да, базовая сумма — это `inv.TotalValue` конкретного игрока (`LootService.luau:151`), где каждый предмет уже мог быть умножен на `nightEvent.LootValueMultiplier` (`1.0`, `1.2`, `1.25`, `1.3` или `1.5` в `RoundController.luau:280`, `NightEvents.luau:23-105`).
- **Другие параметры игрока:** учитывается только `prevStreak` (предыдущая серия успешных рейдов, от `+0%` до `+50%`). Отдельно при выполнении ежедневного контракта (`DataService.luau:298-307`) к `cash.Value` может добавиться фиксированная награда контракта (`400–600`), которая не входит в переменную `payout`.
- **Изоляция баланса:** у каждого игрока свой `player.leaderstats.Cash` и своя запись `playerStats[player].Cash`; общий баланс команды не используется.

---

## 4. Формула командного бонуса

Реализация: `CoopService.luau:247-253` и `RoundController.luau:416-425`:

```lua
local alivePlayersCount = 0
for _, p in Players:GetPlayers() do
    if not (isPlayerEliminatedFn and isPlayerEliminatedFn(p)) then
        alivePlayersCount += 1
    end
end
local coopBonusPercent = CoopService.CalculateCoopBonusPercent(alivePlayersCount)
```

$$\text{coopBonusPercent} = \begin{cases} 0, & \text{если } \text{alivePlayersCount} \le 1 \\ \min((\text{alivePlayersCount} - 1) \times 15,\; 45), & \text{если } \text{alivePlayersCount} > 1 \end{cases}$$

1. **Условия получения:** в момент эвакуации игрока на сервере должно быть $> 1$ неэлиминированных игроков (`alivePlayersCount >= 2`).
2. **Размер:** `+15%` за каждого дополнительного живого игрока (2 игрока → `+15%`, 3 → `+30%`, 4+ → максимум `+45%`).
3. **Кому начисляется:** каждому эвакуировавшемуся игроку индивидуально на его `streakPayout`.
4. **Зависимость от количества игроков:** линейная, от `alivePlayersCount` с капом `+45%`.
5. **Если эвакуируется только один участник (в соло или второй погиб/вышел до этого):** `alivePlayersCount = 1`, `coopBonusPercent = 0%`.
6. **Если второй игрок погибает или отключается:**
   - **До** эвакуации первого: `isPlayerEliminatedFn(p) == true` или игрок удалён из `Players` → `alivePlayersCount = 1`, первый получает `0%`.
   - **После** эвакуации первого: первый уже получил `+15%` в момент своей эвакуации (`RoundController.luau:422`), так как бонус фиксируется в момент выхода каждого игрока.
   - Если второй игрок в состоянии `Downed` (ещё не элиминирован) в момент эвакуации первого: `isPlayerEliminatedFn(p)` равно `false`, поэтому он учитывается в `alivePlayersCount`.
7. **Повторное начисление бонуса:** невозможно в пределах одного раунда, так как весь блок эвакуации (строки `398–542`) защищён проверкой `if inv and not inv.Escaped then` и немедленным выставлением `inv.Escaped = true` на строке `406`.

---

## 5. Объяснение результатов `+487` и `+311`

Из реализации следует, почему два игрока в одном кооперативном рейде получили разные некруглые суммы:
1. Каждый игрок собирает собственный набор предметов (`inv.TotalValue` индивидуален) и имеет собственный `prevStreak` (`LootLogic.ApplyStreakBonus`).
2. Стоимость предметов в рейде масштабируется ночным событием (`NightEvents.ScaleLootValue` с множителями `1.2`, `1.25`, `1.3`, `1.5`), а итоговая выплата дополнительно умножается на `(100 + coopBonusPercent) / 100` (для 2 живых игроков это `1.15`) и округляется вниз через `math.floor`.
3. Например, при `coopBonusPercent = 15%`:
   - $\lfloor 424 \times 1.15 \rfloor = \lfloor 487.6 \rfloor = 487$
   - $\lfloor 271 \times 1.15 \rfloor = \lfloor 311.65 \rfloor = 311$

> [!NOTE]
> В отчёте о ручном тесте не зафиксированы точные списки предметов (`inv.Items`), `prevStreak` каждого игрока и выпавший `NightEvent`, поэтому точный состав корзин для `487` и `311` не восстанавливается без логов/скриншотов Summary.

---

## 6. Проверка защиты от повторного начисления

| Сценарий атаки / гонки | Защита в коде | Оценка |
|---|---|---|
| Повторное нажатие кнопки / повторный вызов `RemoteEvent` | Кнопки/ремоута эвакуации не существует. `ExtractionProgress` и `ShowRaidSummary` — только `FireClient` (`Remotes.luau:34, 40`). Все `OnServerEvent` (`init.server.luau`, `LootService`, `LoadoutService`, `UpgradeService`, `CosmeticsService`) не выдают награду за эвакуацию. | **Защищено** |
| Повторная обработка завершения рейда | В цикле эвакуации (`RoundController.luau:398, 406`) проверяется `not inv.Escaped` и сразу ставится `inv.Escaped = true`. В конце раунда (`RoundController.luau:583-601`) ветка проигрыша проверяет `elseif inv and not inv.Escaped`, поэтому эвакуированный игрок не обрабатывается повторно. | **Защищено** |
| Одновременная эвакуация двух игроков | Цикл `for player, _ in inZone do` (`RoundController.luau:396`) выполняется в одной серверной корутине последовательно; `inv.Escaped = true` выставляется синхронно до `SavePlayerData`. | **Защищено от дублирования** *(см. P2-01 по задержке цикла)* |
| Повторный вызов функции начисления | Логика начисления встроена в `RoundController.StartGameLoop` и не экспортирована как публичный API, доступный клиенту или внешним хэндлерам. | **Защищено** |
| Повторное подключение игрока (`Rejoin`) | При входе во время `LootPhase`/`ExtractionPhase` (`InitPlayer`, `init.server.luau:325`) игрок помечается как элиминированный и спавнится в Hideout; при выходе в `ExtractionPhase` после эвакуации `ShouldDropLoot` возвращает `false` (`LootLogic` / `RaidProgression`). | **Защищено** |
| Повторная попытка сохранить награду | Повторные вызовы `DataService.SavePlayerData` перезаписывают профиль текущим `cash.Value` (идемпотентная запись снимка профиля, а не инкремент `+payout` в DataStore). | **Защищено** |

---

## 7. Проверка сохранения

1. **Момент обновления баланса:** `cash.Value += payout` (`RoundController.luau:426`) выполняется на сервере сразу при завершении 5-секундной эвакуации, синхронно обновляя `playerStats[player].Cash` (`DataService.luau:410-414`).
2. **Момент записи в DataStore:** сразу на строке `RoundController.luau:492` (`DataService.SavePlayerData(player)`). Дополнительно работают:
   - фоновый ретрай при сбое эвакуационного сейва (`RoundController.luau:504-518`, 3 попытки);
   - автосейв каждые 180 секунд (`DataService.luau:782-792`);
   - финальный сейв при `PlayerRemoving` (`DataService.luau:718`, с ожиданием активного сейва/покупки) и `game:BindToClose` (`init.server.luau:739-760`).
3. **Визуальная награда vs потеря при выходе:**
   - В **Studio без API Services** (`playerSessionOnlyMode[player] == true`) награда существует только в памяти сессии (ожидаемое поведение `RT-12`).
   - В **Production** `ShowRaidSummary` отправляется на строке `536` **после** попытки `SavePlayerData` (`492`). Если DataStore полностью недоступен в момент эвакуации И остаётся недоступным до истечения lease (180s) после выхода игрока, награда может остаться только в памяти и не попасть в DataStore — при этом игрок видит уведомление `ExtractionSaveDelayed` (`RoundController.luau:501`), а `finalizePlayerRemoval` не снимает session lock (`DataService.luau:734-737`).
4. **Повторная выдача после reconnect:** исключена, так как новый `Player` получает свежий инвентарь в Hideout и в активный рейд не допускается (`init.server.luau:325`).
5. **Риск при одновременной эвакуации:** дублирования нет; возможна только задержка обработки второго игрока на время `UpdateAsync` первого (см. `P2-01`).

---

## 8. Найденные дефекты (P0–P3)

Критических дефектов (**P0/P1**) не обнаружено. Выявлены **3 неблокирующих замечания (P2)**:

| ID | Приоритет | Файл и строки | Описание и последствия |
|---|---|---|---|
| **P2-01** | **P2** | `NightRaid/src/server/RoundController.luau:492` | `DataService.SavePlayerData(player)` вызывается синхронно внутри цикла `for player, _ in inZone do`. При одновременной эвакуации 2+ игроков или временной задержке/ретрае DataStore (до `0.5s + 1.0s` backoff) весь цикл `ExtractionPhase` (включая прогресс-бар эвакуации и запись Replay для остальных игроков) замораживается до завершения `UpdateAsync`. |
| **P2-02** | **P2** | `NightRaid/src/server/RoundController.luau:416-422` | `alivePlayersCount` перебирает `Players:GetPlayers()`, а не `raidParticipants`. В текущей логике поздние игроки помечены `Eliminated`, поэтому не учитываются, однако прямая фильтрация по `raidParticipants` надёжнее от случайного учёта не-участника. |
| **P2-03** | **P2** | `NightRaid/src/server/CoopService.luau:247-253`, `NightRaid/tests/RaidProgression.spec.luau` | `CalculateCoopBonusPercent` размещён в `CoopService` (зависит от Roblox `Remotes`), а итоговая формула `math.floor(streakPayout * (100 + coopBonusPercent) / 100)` — инлайн в `RoundController`. Из-за этого расчёт командного бонуса и комбинированной выплаты не покрыт чистыми Luau-тестами в Lune. |

---

## 9. Отсутствующие тесты

В [`NightRaid/tests/RaidProgression.spec.luau`](../NightRaid/tests/RaidProgression.spec.luau) уже протестированы `LootLogic.ApplyStreakBonus`, `RaidProgression.ApplyOutcome` и `CanParticipateInExtraction`, но **отсутствуют** unit-тесты на следующие сценарии:

1. Разные индивидуальные награды двух игроков с разным `inv.TotalValue` и разным `prevStreak`.
2. Корректное начисление командного бонуса (`0%` при 1 игроке, `+15%` при 2, `+30%` при 3, кап `+45%` при 4+).
3. Отсутствие повторного начисления при `inv.Escaped == true`.
4. Одновременная эвакуация двух игроков без потери/дублирования выплаты.
5. Эвакуация одного игрока при гибели/выходе второго (`coopBonusPercent == 0%`).
6. Повторный вызов обработки завершения раунда (`escapedCount`/`eliminatedCount` не пересчитывают эвакуированного как проигравшего).

---

## 10. Рекомендации по исправлению (отдельный план вне текущего аудита)

1. **Для `P2-03` и тестов:** перенести `CalculateCoopBonusPercent` и чистый хелпер расчёта итоговой выплаты (`CalculateExtractionPayout(totalValue, prevStreak, aliveParticipantsCount)`) в `CoopLogic.luau` / `LootLogic.luau`, оставив в `CoopService` прокси-обёртку для обратной совместимости, и добавить 6 детерминированных тестов в `NightRaid/tests/RaidProgression.spec.luau`.
2. **Для `P2-01`:** вынести `DataService.SavePlayerData(player)` (и `ShowRaidSummary` после него или асинхронно по игроку) в `task.spawn(function() ... end)` после синхронного обновления `inv.Escaped = true`, `cash.Value += payout`, `Raids`/`Streak` и трофеев/контрактов, чтобы медленный DataStore одного игрока не тормозил `ExtractionPhase` для второго.
3. **Для `P2-02`:** считать `alivePlayersCount` по `raidParticipants` (с проверкой `p.Parent == Players` и `not isPlayerEliminatedFn(p)`).

---

## 11. Итоговый вердикт

**`UNVERIFIED`**

- **По коду:** кооперативная система наград спроектирована корректно — награды индивидуальны, командный бонус (`+15%` за живого напарника, до `+45%`) рассчитывается серверно-авторитетно, а защита от дублирования через `inv.Escaped = true` и отсутствие клиентских reward-ремоутов надёжна.
- **Почему `UNVERIFIED`, а не `PASS`:** по правилам аудита для закрытия `RT-02` в `PASS` требуется фактическое подтверждение в Studio, что при 2 эвакуировавшихся клиентах оба получили уведомление `TeamBonusNotice` (`+15%`) и итоговые суммы `+487` / `+311` соответствовали их фактическому `inv.TotalValue` и `prevStreak`.

---

## 12. Investigation: Missing `TeamBonusNotice`

### 12.1. Серверная отправка уведомления (`RoundController.luau`)

- **Расчёт `coopBonusPercent` (`RoundController.luau:416-422`):**
  ```lua
  local alivePlayersCount = 0
  for _, p in Players:GetPlayers() do
      if not (isPlayerEliminatedFn and isPlayerEliminatedFn(p)) then
          alivePlayersCount += 1
      end
  end
  local coopBonusPercent = CoopService.CalculateCoopBonusPercent(alivePlayersCount)
  ```
- **Условие и вызов отправки (`RoundController.luau:529-534`):**
  ```lua
  if coopBonusPercent > 0 then
      Remotes.InventoryUpdated:FireClient(player, inv, {
          Key = "TeamBonusNotice",
          Args = { coopBonusPercent },
      })
  end
  ```
- **Условия, при которых сервер НЕ отправляет `TeamBonusNotice`:**
  1. `alivePlayersCount <= 1` (`coopBonusPercent == 0`), то есть все остальные игроки в `Players:GetPlayers()` помечены `eliminatedPlayers[p] == true` или отключились до момента эвакуации данного игрока.
  2. Игрок не прошёл фильтр эвакуации (`inv == nil`, `inv.Escaped == true`, `Health <= 0`, `IsDowned == true`, `Eliminated == true` на строках `389–398`).

### 12.2. Клиентская обработка (`init.client.luau`, `Locale.luau`)

- **Регистрация ключа (`Locale.luau:152`):**
  - `["TeamBonusNotice"] = { en = "Co-op bonus: +%d%% payout for surviving squad!", ru = "Командный бонус: +%d%% к выручке за выживший отряд!" }`
  - `Locale.Resolve` (`Locale.luau:316-343`) корректно подставляет `coopBonusPercent` (`+15%`) через `Locale.FormatForLanguage`.
- **Имена `RemoteEvent`:**
  - Сервер (`Remotes.luau:33`): `"InventoryUpdated"`.
  - Клиент (`init.client.luau:31`): `networkFolder:WaitForChild("InventoryUpdated")` — имена полностью совпадают.
- **Подписка и отображение (`init.client.luau:789-840, 2498-2513, 2614`):**
  - Подписка `inventoryUpdatedEvent.OnClientEvent` создаётся внутри `CreateMainUI()` (`task.spawn(CreateMainUI)` на строке `2614`) без предварительных блокирующих задержек; остальные тосты (`MapAnnounce`, `LootPickedUpNotice`) и `ShowRaidSummary` (строка `2529`) через этот же поток работают.
  - При получении `message` вызывается `ShowToast(resolvedMessage)` (`init.client.luau:2510`).
  - Контейнер `toastContainer` (`init.client.luau:789-795`) расположен в левом верхнем углу (`UDim2.new(0, 20, 0, 20)`, `ZIndex = 60`), вмещает **не более 4 тостов** (`if #children >= 4 then children[1]:Destroy()` на строке `810-812`), и каждый тост уничтожается через **4.0 секунды** (`task.delay(4.0, ...)` на строке `835-839`).
  - В том же кадре эвакуации (`RoundController.luau:536`) открывается центральное окно `summaryModal` (`init.client.luau:935-942, 2541`, `ZIndex = 70`), которое **не содержит** информации о командном бонусе (`SummarySuccessDetails` выводит только `itemCount`, `lootValue` и `totalCash`).

### 12.3. Последовательность эвакуации двух игроков по шагам

Проверка всех присваиваний `eliminatedPlayers` в `init.server.luau` (`133, 192, 308, 726`) подтверждает: **эвакуация НЕ выставляет `eliminatedPlayers[player] = true`**. Первый эвакуировавшийся игрок меняет только `inv.Escaped = true` (`RoundController.luau:406`) и остаётся в `Players:GetPlayers()` как неэлиминированный участник.

1. **Игрок 1 завершает 5с в зоне эвакуации (`RoundController.luau:405-541`):**
   - `inv1.Escaped = true`.
   - `alivePlayersCount`: Игрок 1 (`not eliminated`) + Игрок 2 (`not eliminated`) = `2` → `coopBonusPercent = 15`.
   - `cash1.Value += payout1` (с учётом `+15%`).
   - Сервер вызывает `InventoryUpdated:FireClient(P1, inv1, { Key = "TeamBonusNotice", Args = { 15 } })` и `ShowRaidSummary:FireClient(P1, ...)`.
   - Игрок 1 телепортируется в своё убежище (`540`).
2. **Игрок 2 завершает 5с в зоне эвакуации (`RoundController.luau:405-541`):**
   - Игрок 1 всё ещё в `Players:GetPlayers()` и `eliminatedPlayers[P1] == false`, поэтому **он считается живым участником для Игрока 2**.
   - `alivePlayersCount = 2` → `coopBonusPercent = 15` (ситуация «первый `+15%`, второй `0%`» при обоих живых и подключённых игроках не возникает).
   - `cash2.Value += payout2` (с учётом `+15%`).
   - Сервер вызывает `InventoryUpdated:FireClient(P2, inv2, { Key = "TeamBonusNotice", Args = { 15 } })` и `ShowRaidSummary:FireClient(P2, ...)`.
3. **Немедленный сброс раунда (`RoundController.luau:553-565`, `223-233`, `LootService.luau:93`):**
   - Так как неэвакуированных не осталось (`anyRemaining == false`), цикл `ExtractionPhase` прерывается **без паузы**, цикл возвращается в `LobbyPhase`, и `LootService.ResetForRound` сразу отправляет обоим игрокам ещё один тост `RoundResetNotice`.

### 12.4. Разделение выводов

- **Подтверждённые дефекты:**
  1. **Отсутствие разбивки бонусов в `ShowRaidSummary` (`RoundController.luau:536`, `init.client.luau:2529-2541`):** экран итогов рейда показывает только итоговый `payout`, не отображая отдельно `coopBonusPercent` (`+15%`) и `streakBonusPercent`.
  2. **Вытеснение тостов без очереди (`init.client.luau:804-812` + `RoundController.luau:443, 476, 524, 530` + `LootService.luau:93`):** `ShowToast` жёстко ограничивает стек 4 сообщениями и сразу удаляет старейшие (`children[1]:Destroy()`). При эвакуации могут подряд прийти `NewTrophyUnlocked`, `ContractCompletedNotice`, `StreakBonusNotification`, `TeamBonusNotice` и сразу же `RoundResetNotice`.
- **Вероятные причины отсутствия `TeamBonusNotice` у обоих игроков в тесте:**
  - Наиболее вероятно, что сервер отправил `TeamBonusNotice`, но тост был либо вытеснен другими `InventoryUpdated`-сообщениями (контракты/трофеи/стрик/`RoundResetNotice`) из 4-слотового `toastContainer`, либо остался незамеченным за 4 секунды в левом верхнем углу экрана в момент всплытия центрального `summaryModal`.
  - *(Примечание: суммы `+487` и `+311` математически совместимы с множителем `1.15`, но сами по себе не доказывают начисление `+15%` без сверки с `inv.TotalValue` и `prevStreak`.)*
- **Нельзя подтвердить без дополнительного Studio-тестирования:**
  - Фактическое значение `alivePlayersCount` и `coopBonusPercent` на сервере в том прогоне (сервер не логирует `coopBonusPercent` в Output).
  - Фактический приход пакета `InventoryUpdated` с `Key = "TeamBonusNotice"` на оба клиента в том прогоне.

### 12.5. Влияние на деньги, требуемое исправление и повторный тест

- **Влияние на начисление денег:** логика начисления `cash.Value += payout` (`RoundController.luau:426`) **не затронута** проблемой отображения тоста; если `alivePlayersCount == 2`, сервер начисляет `+15%` независимо от того, увидел ли игрок тост.
- **Требуемое исправление (для отдельного fix-PR, вне текущего аудита):**
  1. Передавать `coopBonusPercent` (и при желании `streakBonusPercent`) в `Remotes.ShowRaidSummary` и отображать строку командного бонуса прямо в `summaryModal` (гарантированная видимость даже после закрытия тостов).
  2. Добавить очередь тостов (или увеличить лимит/задержку перед `RoundResetNotice`) в `ShowToast`, чтобы одновременные уведомления эвакуации не вытесняли друг друга.
  3. Для диагностики в Studio добавить логирование на сервере (или проверку в тесте) `inv.TotalValue`, `prevStreak`, `coopBonusPercent` и `payout` при эвакуации.
- **Необходимый повторный тест (`RT-02`):**
  1. Запустить Studio Local Server (2 клиента), зафиксировать в инвентаре каждого игрока стоимость лута (`inv.TotalValue`) и текущий `Streak` до входа в зону эвакуации.
  2. Эвакуироваться обоими игроками с небольшой паузой, проверить левый верхний угол экрана на наличие тоста `TeamBonusNotice` и сверить начисленную сумму по формуле $\lfloor \lfloor \text{TotalValue} \times (1 + \text{streak\%}) \rfloor \times 1.15 \rfloor$.

---

## 13. Verification Update: PR #53 (`fix/rt02-team-bonus-summary` @ `6dd02e3`)

В рамках **PR #53** (`fix/rt02-team-bonus-summary` → `chore/rc-phase8-9-audit`, commit `6dd02e322f6093c969fb78e99069b5bf1d28446a`) устранены замечания `P2-02`, `P2-03` и UI-разбивка `ShowRaidSummary`:

1. **Подсчёт команды по `raidParticipants` вместо `Players:GetPlayers()`:**
   - В [`CoopLogic.luau`](../NightRaid/src/shared/CoopLogic.luau#L52-L64) добавлена чистая функция `CoopLogic.CountSurvivingParticipants(participants, isConnected, isEliminated)`.
   - В [`RoundController.luau`](../NightRaid/src/server/RoundController.luau#L417-L429) `alivePlayersCount` теперь считается строго по `raidParticipants` с фильтрацией `p.Parent == Players` и `not isPlayerEliminatedFn(p)`.
   - Посторонние игроки в лобби, выбывшие (`Eliminated`) и отключившиеся игроки исключены из подсчёта.
   - Ранее эвакуировавшийся участник (`inv.Escaped = true`) **не** помечается как элиминированный и остаётся в `raidParticipants`, поэтому учитывается как выживший напарник при расчёте бонуса для следующего эвакуирующегося игрока.
2. **Серверная разбивка награды и UI итогов рейда:**
   - В [`CoopLogic.luau`](../NightRaid/src/shared/CoopLogic.luau#L66-L86) добавлена `CalculateExtractionReward`; `RoundController.luau` передаёт `summaryBreakdown` (`BaseLootValue`, `StreakBonusPercent`, `StreakPayout`, `CoopBonusPercent`, `FinalPayout`, `TotalCash`) 5-м аргументом в `Remotes.ShowRaidSummary:FireClient`.
   - В [`init.client.luau`](../NightRaid/src/client/init.client.luau#L935-L966) и [`Locale.luau`](../NightRaid/src/shared/Locale.luau#L106-L115) `summaryModal` отображает индивидуальную разбивку на EN и RU (скрывая нулевые бонусы и поддерживая live-смену языка). Экономика (`0%` / `15%` / `30%` / `45%`, streak, цены, контракты, DataStore) не изменена.
3. **Новые автоматические тесты ([`RaidProgression.spec.luau:726-816`](../NightRaid/tests/RaidProgression.spec.luau#L726-L816)):**
   - Кооперативные проценты (`1 → 0%`, `2 → 15%`, `3 → 30%`, `4/5+ → 45%`), комбинированный бонус со `Streak`, округление `math.floor`, нулевой лут, независимость выплат двух игроков (`424 → 487`, `271 → 311`).
   - Выбор участников по `raidParticipants` (посторонний в лобби, последовательная эвакуация, выбывший, отключившийся) и паритет округления с `LootLogic.ApplyStreakBonus`.
4. **Статус проверок и `RT-02`:**
   - **Rojo 7.7.1 (`default.project.json` и `test.project.json`):** `PASS`.
   - **Selene / Lune / GitHub Actions:** `NOT RUN` (локально `selene` и `lune` не установлены; CI настроен только на `main`).
   - **Итоговый статус `RT-02`:** **`UNVERIFIED`** до повторной ручной проверки в **Roblox Studio** (2+ клиента, проверка `SummaryModal` и `Cash` на EN/RU).
