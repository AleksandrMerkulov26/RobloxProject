# Release Candidate Checklist — NightRaid

> [!IMPORTANT]
> Статус `PASS` выставляется **только** после фактического выполнения проверки и осмотра результата.
> В текущей локальной среде Windows CLI-инструменты `selene`, `rojo`, `lune` и `gh` не установлены, а runtime-тесты в **Roblox Studio** ещё не проводились (`TEST-00`). Все невыполненные проверки честно отмечены как `NOT TESTED`.

---

## 1. Автоматические CI-тесты (GitHub Actions / Lune)

Конфигурация CI: [`.github/workflows/night-raid-ci.yml`](../.github/workflows/night-raid-ci.yml)

| ID | Проверка | Предусловия | Последовательность действий | Ожидаемый результат | Критичность | Способ подтверждения | Статус |
|---|---|---|---|---|---|---|---|
| **CI-01** | Детерминированные unit-тесты логики (`RaidProgression.spec.luau`) | Установлен `lune` (через Rokit в CI) | `cd NightRaid && lune run tests/RaidProgression.spec.luau` | Выход `0`, `0` ошибок; покрыты прогрессия, лут, `DataPersistenceLogic`, `CoopLogic`, `Locale`, `MapConfigs`, `ReplayLogic`, `HideoutDecoConfig`, per-player isolation | **P0** | Лог запуска `lune` (локально или GitHub Actions) | **NOT TESTED** *(локально `lune` отсутствует; требуется прогон в CI или локально)* |
| **CI-02** | Production Rojo Build | Установлен `rojo` 7.7.1 | `cd NightRaid && rojo build default.project.json --output /tmp/NightRaid.rbxlx` | Выход `0`, файл собран, `src/tests` исключён | **P0** | Вывод `rojo build` и проверка дерева `.rbxlx` | **NOT TESTED** *(локально `rojo` отсутствует)* |
| **CI-03** | Test Rojo Build | Установлен `rojo` 7.7.1 | `cd NightRaid && rojo build test.project.json --output /tmp/NightRaidTests.rbxlx` | Выход `0`, тестовый плейс собран с `src/tests` | **P1** | Вывод `rojo build` | **NOT TESTED** *(локально `rojo` отсутствует)* |

---

## 2. Статические проверки кода и конфигурации

| ID | Проверка | Предусловия | Последовательность действий | Ожидаемый результат | Критичность | Способ подтверждения | Статус |
|---|---|---|---|---|---|---|---|
| **STAT-01** | Линтинг Luau (`selene`) | Установлен `selene` 0.32.0 | `cd NightRaid && selene src --allow-warnings` | Выход `0`, `0` ошибок синтаксиса и типов | **P0** | Лог `selene` | **NOT TESTED** *(локально `selene` отсутствует)* |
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
| **RT-10** | Session Lock | Профиль загружен на сервере | Проверить обновление `_SessionLock` (раз в 60с, lease 180с) и снятие при выходе / `BindToClose` | При штатном выходе lock снимается; `BindToClose` дожидается завершения отложенных удалений и покупок | **P0** | Studio Output + DataStore проверка | **NOT TESTED** |
| **RT-11** | DataStore failure (ошибка сохранения/покупки) | Имитация сбоя DataStore (или отказ сети) | Попытка покупки при ошибке `SavePlayerData` | Cash и предмет откатываются в памяти; клиент получает локализованное уведомление `SavePurchaseFailed` | **P0** | Studio с моком/отключением API | **NOT TESTED** |
| **RT-12** | Studio session-only fallback & изоляция игроков | Studio с отключённым DataStore API | Зайти 1 или 2 игроками, купить Upgrade/Cosmetic/HideoutDeco | Игрок не кикается, получает стартовый профиль, покупки работают в памяти на время сессии; ошибка одного игрока не ломает сохранение другого | **P0** | Studio без API Services + Output | **NOT TESTED** |
| **RT-13** | Отсутствие потери данных при повторном входе | Профиль уже сохранён в DataStore | Выйти во время или сразу после покупки / рейда и перезайти | Нет отката прогресса и нет зависшего вечного lock | **P0** | Studio Play | **NOT TESTED** |
| **RT-14** | Лидерборды | Игрок в Hideout | Открыть терминал/UI лидерборда в Studio и в Production | В Studio корректно не падает (пустой/тестовый режим); в Production отображает топ с кэшем/лимитом | **P1** | Studio Play + Prod test | **NOT TESTED** |
| **RT-15** | Покупки и сохранение Hideout Decorations | Игрок в `LobbyPhase` у `DealerCounter` | Купить декорацию (`ArmoredDoor`, `GoldTrophyStand`, `NeonSign` и др.), проверить 3D-модель в убежище, перезайти | Списывается Cash, 3D-декор появляется в убежище без блокировки прохода, сохраняется после перезахода | **P1** | Studio Play | **NOT TESTED** |
| **RT-16** | Field Guide (онбординг) | Игрок в игре | Открыть Field Guide кнопкой HUD или `[H]`, пролистать разделы, закрыть | Модальное окно открывается, читаемо на всех разрешениях, закрывается по `[Esc]` / кнопке | **P1** | Studio Play | **NOT TESTED** |
| **RT-17** | Settings (настройки и SFX) | Игрок в игре | Открыть Settings, изменить громкость/SFX и настройки, закрыть и проверить звук | Настройки применяются сразу, интерфейс не перекрывается | **P1** | Studio Play | **NOT TESTED** |
| **RT-18** | Переключение языка (EN / RU) | Игрок в игре (или 2 клиента с разными языками) | Переключить язык в Settings; проверить HUD, Field Guide, Wardrobe, тосты и промпты | Весь интерфейс и уведомления обновляются в реальном времени без оставшихся непереведённых строк | **P1** | Studio Local Server (2 клиента EN + RU) | **NOT TESTED** |
| **RT-19** | HUD и уведомления | Игрок в рейде и в убежище | Получить урон, подобрать лут, взломать сейф, активировать тревогу, завершить контракт | Полоса здоровья, статус Downed, тост-уведомления и счётчики отображаются вовремя и не наслаиваются | **P0** | Studio Play | **NOT TESTED** |
| **RT-20** | Мобильное управление | Studio Device Emulator (Phone / Tablet) | Проверить ходьбу, присед, фонарь, дым, крюк, рюкзак и динамическую кнопку `⚡` Taser при экипировке | Кнопки не перекрывают HUD, не мешают камере/джойстику, Taser появляется при наличии | **P1** | Studio Device Emulator | **NOT TESTED** |
| **RT-21** | Gamepad управление | Подключённый геймпад / эмулятор в Studio | Навигация по Field Guide, Settings, Loadout, Backpack, HideoutDeco и управление в рейде (`L1`, `R2`, `R3`, `B`, D-Pad) | Фокус устанавливается при открытии окон и возвращается при закрытии; нет потери фокуса | **P1** | Studio с геймпадом | **NOT TESTED** |
| **RT-22** | Replay (миникарта после рейда) | Завершённый рейд | Открыть экран Replay после рейда на каждой карте | Траектории игрока и охранников совпадают с границами карты, воспроизведение работает плавно | **P1** | Studio Play | **NOT TESTED** |
| **RT-23** | Все три карты (`Warehouse`, `Archive`, `Docks`) | Запуск рейдов до выпадения всех 3 карт | Проверить потолки (`RoofY`), стены, проходы, спавн ключ-карт (вкл. 3-й ярус `Docks`), патрули, камеры и лазеры | Нет дыр в крыше, нет застрявших ключ-карт, AI не застревает насмерть в геометрии | **P0** | Studio Play (все 3 карты) | **NOT TESTED** |

---

## 4. Проверки, требующие отдельной Production / Creator Hub среды

| ID | Проверка | Предусловия | Последовательность действий | Ожидаемый результат | Критичность | Способ подтверждения | Статус |
|---|---|---|---|---|---|---|---|
| **PROD-01** | Настройки Experience в Roblox Creator Hub | Доступ к Creator Hub | Проверить Max Players (`4`), Privacy/Maturity, Permissions, API Access, отсутствие платных/неавторизованных зависимостей | Все настройки соответствуют 1–4 co-op extraction игре | **P0** | Скриншот/проверка Creator Hub | **NOT TESTED** |
| **PROD-02** | Production DataStore, Leaderboard и Analytics | Опубликованный приватный плейс (Closed Beta / Staging) | Сыграть 2+ рейда в опубликованном плейсе, проверить `PlayerProgress_v3`, `WeeklyCash_v2_*`, `GameAnalytics_v1` | Данные пишутся и читаются без ошибок, не пересекаются со Studio-тестами | **P0** | Creator Hub / Live test server | **NOT TESTED** |
| **PROD-03** | Store Listing и медиа-ассеты | [`NightRaid/STORE_LISTING.md`](../NightRaid/STORE_LISTING.md) + Creator Hub | Сверить описание, клавиши (`[H]` Field Guide, Settings, Hideout Decos), иконку и скриншоты с реальной игрой | Описание и скриншоты полностью соответствуют текущему билду | **P1** | Инспекция `STORE_LISTING.md` и страницы игры | **NOT TESTED** *(в `STORE_LISTING.md` ещё не добавлены `[H]` Field Guide, Settings и Hideout Decos)* |
| **PROD-04** | Ограниченный запуск (Closed Beta / Soft Launch) | Все пункты P0 = `PASS` | Открыть доступ ограниченной группе игроков перед полным публичным релизом | Нет массовых ошибок DataStore, крашей или блокирующих багов | **P0** | Метрики и отзывы Closed Beta | **NOT TESTED** |
