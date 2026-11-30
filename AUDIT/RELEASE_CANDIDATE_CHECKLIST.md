# Release Candidate Checklist — NightRaid

> [!IMPORTANT]
> **Авторитетная дорожная карта:** [`../ANTIGRAVITY_RELEASE_ROADMAP_V2.md`](../ANTIGRAVITY_RELEASE_ROADMAP_V2.md) (задачи `NR-001`–`NR-023`, в том числе `NR-006` Studio runtime acceptance и `NR-007` DataStore staging).
>
> **Разделение CI-свидетельств:**
> - **Актуальный подтверждённый CI (`main` @ `59aa0f2`, после PR #53/#54):** run [`46499513549`](https://github.com/AleksandrMerkulov26/RobloxProject/actions/runs/46499513549) — `success` (`Selene`, production Rojo build, test Rojo build, **281/281** проверок Lune).
> - **Исторический CI в таблице ниже (`827abf2b`, до PR #53/#54):** run `46300470561` (`success`) + локальная сборка `Rojo 7.7.1`.
> - **Runtime-тесты в Roblox Studio (`TEST-00` / `RT-01`–`RT-23`):** ещё **не выполнялись** (`NOT TESTED`). Статус `PASS` выставляется только после фактического прогона в Studio.

---

## 1. Автоматические CI-тесты (GitHub Actions / Lune)

Конфигурация CI: [`.github/workflows/night-raid-ci.yml`](../.github/workflows/night-raid-ci.yml)

| ID | Проверка | Предусловия | Последовательность действий | Ожидаемый результат | Критичность | Способ подтверждения | Статус |
|---|---|---|---|---|---|---|---|
| **CI-01** | Детерминированные unit-тесты логики (`RaidProgression.spec.luau`) | Установлен `lune` (через Rokit в CI) | `cd NightRaid && lune run tests/RaidProgression.spec.luau` | Выход `0`, `0` ошибок; покрыты прогрессия, лут, `DataPersistenceLogic`, `CoopLogic`, `Locale`, `MapConfigs`, `ReplayLogic`, `HideoutDecoConfig`, per-player isolation | **P0** | GitHub Actions run `46300470561` (`main` @ `827abf2b`), step 9 | **PASS (CI)** *(локально `lune` отсутствует)* |
| **CI-02** | Production Rojo Build | Установлен `rojo` 7.7.1 | `rojo build NightRaid/default.project.json --output <tmp>/NightRaid_prod.rbxlx` | Выход `0`, файл собран, `src/tests` исключён, лишних RemoteEvents/объектов нет | **P0** | Локальный запуск `Rojo 7.7.1` + инспекция XML-дерева и CI run `46300470561` step 6 | **PASS** |
| **CI-03** | Test Rojo Build | Установлен `rojo` 7.7.1 | `cd NightRaid && rojo build test.project.json --output /tmp/NightRaidTests.rbxlx` | Выход `0`, тестовый плейс собран с `src/tests` | **P1** | GitHub Actions run `46300470561` (`main` @ `827abf2b`), step 7 | **PASS (CI)** |

---

## 2. Статические проверки кода и конфигурации

| ID | Проверка | Предусловия | Последовательность действий | Ожидаемый результат | Критичность | Способ подтверждения | Статус |
|---|---|---|---|---|---|---|---|
| **STAT-01** | Линтинг Luau (`selene`) | Установлен `selene` 0.32.0 | `cd NightRaid && selene src --allow-warnings` | Выход `0`, `0` ошибок (статический линтер Luau: синтаксис, неиспользуемые переменные и API Roblox; не является полной проверкой типов уровня `luau-analyze`) | **P0** | GitHub Actions run `46300470561` (`main` @ `827abf2b`), step 5 | **PASS (CI)** *(локально `selene` отсутствует)* |
| **STAT-02** | Исключение тестовых скриптов из production-конфига | Доступ к `default.project.json` и `NightRaid/default.project.json` | Проверить маппинги путей в обоих конфигах | Оба конфига мапят только `src/shared`, `src/server`, `src/client`; `src/tests` и `tests/` не включены | **P0** | Инспекция [`NightRaid/default.project.json`](../NightRaid/default.project.json) и [`default.project.json`](../default.project.json) | **PASS** *(подтверждено инспекцией)* |
| **STAT-03** | Разделение DataStore (Studio vs Production) | Доступ к серверным сервисам | Проверить имена хранилищ и ветки `RunService:IsStudio()` | `DataService`: `PlayerProgress_Test_v1` (Studio) / `PlayerProgress_v3` (Prod); `LeaderboardService` и `AnalyticsService` пропускают DataStore в Studio | **P0** | Инспекция `DataService.luau`, `LeaderboardService.luau`, `AnalyticsService.luau` | **PASS** *(подтверждено инспекцией)* |
| **STAT-04** | Отсутствие секретов, debug-команд и заглушек | Доступ к репозиторию | Поиск `TODO`, `FIXME`, `HACK`, `DEBUG`, `TEST_ONLY`, ключей и `.env` в `NightRaid/src` | 0 debug-команд, 0 секретов/токенов | **P0** | Поиск по исходникам `NightRaid/src/**/*.luau` | **PASS** *(подтверждено поиском)* |

---

## 3. Runtime-проверки в Roblox Studio (`TEST-00`)

### Инструкция по запуску тестовой среды в Roblox Studio

1. **Синхронизация проекта через Rojo:**
   - В терминале из папки `NightRaid` запустить `rojo serve default.project.json` (или из корня репозитория `rojo serve`).
   - В Roblox Studio открыть плагин Rojo и нажать **Connect**.
2. **Подготовка настроек Studio:**
   - `Game Settings → Security`: включить **Enable Studio Access to API Services** (для проверки реального DataStore `PlayerProgress_Test_v1`).
   - Для теста **Studio session-only fallback (`RT-12`)**: временно отключить API Services или не публиковать плейс, чтобы `DataStore` возвращал ошибку при `UpdateAsync`/`GetAsync`.
3. **Запуск мультиплеерной сессии (2 клиента + 1 сервер):**
   - Вкладка **TEST → Clients and Servers**: выбрать `Server: 1`, `Players: 2` и нажать **Start**.
   - Убедиться, что оба клиента загрузились в свои личные убежища (разные слоты Hideout) и видят `LobbyPhase`.

### Сценарии Runtime-тестирования

| ID | Сценарий | Предусловия | Последовательность действий | Ожидаемый результат | Критичность | Способ подтверждения | Статус |
|---|---|---|---|---|---|---|---|
| **RT-01** | Соло-рейд (полный цикл) | 1 игрок в `LobbyPhase` | Нажать Start Raid → собрать лут → открыть/взломать Vault → дойти до Extraction → простоять 5с → Summary → вернуться в Lobby → начать 2-й рейд | Начисляются Cash, Raids (+1), Streak (+1); игрок возвращается в убежище с полным HP; 2-й рейд стартует без старого лута/состояний | **P0** | Ручной прогон в Roblox Studio (1 клиент) | **NOT TESTED** |
| **RT-02** | Кооперативный рейд (2 игрока) | 2 клиента в одной сессии (`LobbyPhase`) | Оба стартуют рейд → собирают лут → координируются через `[V]` Radio Ping → оба эвакуируются | Оба игрока участвуют в рейде, видят пинги друг друга, оба получают награды и командный бонус без дублирования | **P0** | Studio Local Server (2 клиента) | **NOT TESTED** |
| **RT-03** | Смерть игрока и переход в `Downed` | Игрок в рейде с >0 HP | Получить летальный урон от охранника/собаки/камеры/лазера | Игрок не умирает мгновенно, а переходит в `Downed` (ragdoll, таймер 30с, HUD показывает состояние Downed) | **P0** | Studio Local Server | **NOT TESTED** |
| **RT-04** | Оживление другим игроком (`Revive`) | Игрок A в `Downed`, Игрок B рядом | Игрок B зажимает `ProximityPrompt` `[E]` на 3.0с (проверить также с классом Support) | Игрок A встаёт из ragdoll, восстанавливает скорость и поворот, получает 45 HP (75 HP с Support) и может эвакуироваться; прямой вызов `RevivePlayer` отклоняется сервером | **P0** | Studio Local Server (2 клиента) + Output | **NOT TESTED** |
| **RT-05** | Окончательная элиминация и дроп лута | Игрок A в `Downed` с лутом | Дать таймеру 30с истечь или получить повторный урон; Игрок B подбирает выпавший лут | Лут выпадает ровно 1 раз; Игрок A переносится в Hideout, помечен как элиминированный и не может вернуться в активный рейд | **P0** | Studio Local Server (2 клиента) | **NOT TESTED** |
| **RT-06** | Эвакуация и начисление наград | Игрок(и) в `ExtractionPhase` | Войти в зону эвакуации и дождаться завершения; проверить, что повторный вход не даёт двойной награды | Награда начислена ровно 1 раз; эвакуированный игрок не может стать элиминированным при истечении таймера | **P0** | Studio Play / Local Server | **NOT TESTED** |
| **RT-07** | Отключение игрока во время рейда | Игрок A в рейде с лутом; Игрок B рядом | (a) Отключить Игрока A в `LootPhase`; (b) Игрок C эвакуируется и отключается в `ExtractionPhase` | (a) Лут падает на месте выхода; (b) лут эвакуированного не падает; данные сохраняются корректно | **P0** | Studio Local Server (закрытие окна клиента) | **NOT TESTED** |
| **RT-08** | Повторное подключение (Rejoin / Late-join) | Активный рейд (`LootPhase`/`ExtractionPhase`) | Подключить нового/вышедшего клиента во время активного рейда | Поздний игрок спавнится в Hideout, не попадает на карту рейда, его Streak не сбрасывается, на следующем рейде он участвует штатно | **P0** | Studio Local Server | **NOT TESTED** |
| **RT-09** | Сохранение и загрузка профиля | API Services включены в Studio | Заработать Cash, купить Upgrade/Cosmetic/Loadout, перезайти в сессию | Cash, Raids, Streak, Loadouts, Upgrades, Cosmetics, Trophies, Contracts загружаются из `PlayerProgress_Test_v1` без потерь | **P0** | Studio Play (2 последовательных запуска) | **NOT TESTED** |
| **RT-10** | Session Lock | API Services включены в Studio; профиль загружен из `PlayerProgress_Test_v1` | Подождать >60с в игре (проверка продления lock), затем штатно остановить сессию (`Stop`) и сразу снова нажать `Play` | В Output нет ошибок `acquireSessionLock` / `renewSessionLock`; повторный вход сразу загружает профиль без блокировки `SessionLock` | **P0** | Studio Output (две последовательные сессии) | **NOT TESTED** |
| **RT-11** | DataStore failure (ошибка сохранения после загрузки) | API Services включены в Studio; профиль успешно загружен (`IsPersistenceAvailable(player) == true`) | Во время активной сессии разорвать сетевой доступ к Roblox DataStore (или отключить сеть) и попытаться купить Upgrade / Cosmetic / HideoutDeco; альтернативно проверить поведение rollback в unit-тестах `RaidProgression.spec.luau` | При ошибке `SavePlayerData` Cash и предмет откатываются в памяти; клиент получает локализованное уведомление `SavePurchaseFailed` | **P0** | Studio Play с разрывом сети после загрузки профиля *(при изначально отключённых API Services срабатывает `RT-12`, а не `RT-11`)* | **NOT TESTED** |
| **RT-12** | Studio session-only fallback & изоляция игроков | API Services **отключены** в Studio (`Game Settings → Security`) | Зайти 1 или 2 клиентами; проверить Output (`Studio DataStore API unavailable; running session-only in-memory profile`), купить Upgrade / Cosmetic / HideoutDeco | Игрок не кикается, получает стартовый профиль, покупки работают в памяти в рамках текущей сессии без ошибок и без записи в production | **P0** | Studio Play без API Services + Output | **NOT TESTED** |
| **RT-13** | Отсутствие потери данных при повторном входе | API Services включены; профиль сохранён в `PlayerProgress_Test_v1` | Завершить рейд или совершить покупку, выйти (остановить сервер) и сразу перезайти | Нет отката прогресса и нет зависшего вечного lock | **P0** | Studio Play (2 последовательных запуска) | **NOT TESTED** |
| **RT-14** | Лидерборды | Игрок в Hideout | Открыть UI лидерборда в Studio | В Studio `LeaderboardService` корректно пропускает `OrderedDataStore` (`isStudio`) и открывает UI без ошибок; реальный топ `WeeklyCash_v2_*` проверяется в `PROD-02` | **P1** | Studio Play (UI без ошибок) + `PROD-02` | **NOT TESTED** |
| **RT-15** | Покупки и сохранение Hideout Decorations | Игрок в `LobbyPhase` у `DealerCounter` | Купить декорацию (`ArmoredDoor`, `GoldTrophyStand`, `NeonSign` и др.), проверить 3D-модель в убежище, перезайти | Списывается Cash, 3D-декор появляется в убежище без блокировки прохода, сохраняется после перезахода | **P1** | Studio Play | **NOT TESTED** |
| **RT-16** | Field Guide (онбординг) | Игрок в игре | Открыть Field Guide кнопкой HUD или `[H]`, пролистать разделы, закрыть | Модальное окно открывается, читаемо на всех разрешениях, закрывается по `[Esc]` / кнопке | **P1** | Studio Play | **NOT TESTED** |
| **RT-17** | Settings (настройки и SFX) | Игрок в игре | Открыть Settings, изменить громкость/SFX и настройки, закрыть и проверить звук | Настройки применяются сразу, интерфейс не перекрывается | **P1** | Studio Play | **NOT TESTED** |
| **RT-18** | Переключение языка (EN / RU) | Игрок в игре (или 2 клиента с разными языками) | Переключить язык в Settings; проверить HUD, Field Guide, Wardrobe, тосты и промпты | Весь интерфейс и уведомления обновляются в реальном времени без оставшихся непереведённых строк | **P1** | Studio Local Server (2 клиента EN + RU) | **NOT TESTED** |
| **RT-19** | HUD и уведомления | Игрок в рейде и в убежище | Получить урон, подобрать лут, взломать сейф, активировать тревогу, завершить контракт | Полоса здоровья, статус Downed, тост-уведомления и счётчики отображаются вовремя и не наслаиваются | **P0** | Studio Play | **NOT TESTED** |
| **RT-20** | Мобильное управление | Studio Device Emulator (Phone / Tablet) | Проверить ходьбу, присед, фонарь, дым, крюк, рюкзак и динамическую кнопку `⚡` Taser при экипировке | Кнопки не перекрывают HUD, не мешают камере/джойстику, Taser появляется при наличии | **P1** | Studio Device Emulator | **NOT TESTED** |
| **RT-21** | Gamepad управление | Подключённый геймпад / эмулятор в Studio | Навигация по Field Guide, Settings, Loadout, Backpack, HideoutDeco и управление в рейде (`L1`, `R2`, `R3`, `B`, D-Pad) | Фокус устанавливается при открытии окон и возвращается при закрытии; нет потери фокуса | **P1** | Studio с геймпадом | **NOT TESTED** |
| **RT-22** | Replay (миникарта после рейда) | Завершённый рейд | Открыть экран Replay после рейда на каждой карте | Траектории игрока и охранников совпадают с границами карты, воспроизведение работает плавно | **P1** | Studio Play | **NOT TESTED** |
| **RT-23** | Все три карты (`Warehouse`, `Archive`, `Docks`) | Доступ к Studio (Edit / Play) | **Геометрия (воспроизводимо без изменения кода):** в Studio Command Bar поочерёдно вызвать `MapBuilder.BuildMap(MapConfigs.Get("Warehouse"), function() end)`, `"Archive"`, `"Docks"` и осмотреть `workspace.HeistFacility` + высоты спавнов (`RoofY`, 3-й ярус `Docks`). **AI/геймплей:** прогнать живые рейды в `Play` по мере ротации | Нет дыр в крыше, нет застрявших ключ-карт, AI не застревает насмерть в геометрии | **P0** | Studio Command Bar (геометрия всех 3 карт) + Studio Play (AI/лазеры) | **NOT TESTED** |

---

## 4. Проверки, требующие отдельной Production / Creator Hub среды

| ID | Проверка | Предусловия | Последовательность действий | Ожидаемый результат | Критичность | Способ подтверждения | Статус |
|---|---|---|---|---|---|---|---|
| **PROD-01** | Настройки Experience в Roblox Creator Hub | Доступ к Creator Hub | Проверить Max Players (`4`), Privacy/Maturity, Permissions, API Access, отсутствие платных/неавторизованных зависимостей | Все настройки соответствуют 1–4 co-op extraction игре | **P0** | Скриншот/проверка Creator Hub | **NOT TESTED** |
| **PROD-02** | Production DataStore, Leaderboard и Analytics | Опубликованный приватный плейс (Closed Beta / Staging) | Сыграть 2+ рейда в опубликованном плейсе, проверить `PlayerProgress_v3`, `WeeklyCash_v2_*`, `GameAnalytics_v1` | Данные пишутся и читаются без ошибок, не пересекаются со Studio-тестами | **P0** | Creator Hub / Live test server | **NOT TESTED** |
| **PROD-03** | Store Listing и медиа-ассеты | [`NightRaid/STORE_LISTING.md`](../NightRaid/STORE_LISTING.md) + Creator Hub | Сверить описание, клавиши (`[H]` Field Guide, Settings, Hideout Decos), иконку и скриншоты с реальной игрой | Описание и скриншоты полностью соответствуют текущему билду | **P1** | Инспекция `STORE_LISTING.md` и страницы игры | **NOT TESTED** *(в `STORE_LISTING.md` ещё не добавлены `[H]` Field Guide, Settings и Hideout Decos)* |
| **PROD-04** | Ограниченный запуск (Closed Beta / Soft Launch) | `TEST-00` (все обязательные P0 runtime-проверки `RT-*` = `PASS`); `PROD-01` = `PASS`; `PROD-02` = `PASS`; желательно завершить `PROD-03` до начала ограниченного запуска | Открыть доступ ограниченной группе игроков перед полным публичным релизом | Нет массовых ошибок DataStore, крашей или блокирующих багов | **P0** | Метрики и отзывы Closed Beta | **NOT TESTED** |
