> [!WARNING]
> **HISTORICAL / SUPERSEDED SNAPSHOT (Post-PR #52, pre-PR #53/#54):** Этот документ отражает состояние на `827abf2b` и заменён авторитетной дорожной картой [`../ANTIGRAVITY_RELEASE_ROADMAP_V2.md`](../ANTIGRAVITY_RELEASE_ROADMAP_V2.md) (baseline `59aa0f2`). Сохранён для истории; актуальные задачи — `NR-001`–`NR-023` в Roadmap v2.

# 09 — Prioritized Release Blockers (Post-PR #52 Audit)

> [!NOTE]
> Статусы сверены с актуальным кодом ветки `main` (commit `827abf2b`, после PR #47–#52).
> Пункты, исправленные в коде, но ещё не прошедшие живую проверку в Roblox Studio, помечены как **Resolved in Code (Unverified in Runtime)** со ссылкой на сценарии в [`RELEASE_CANDIDATE_CHECKLIST.md`](./RELEASE_CANDIDATE_CHECKLIST.md).

---

## 1. Active P0 Release Blockers (Must Complete Before Public Release)

| ID | Category | Location | Status | Summary |
|---|---|---|---|---|
| **TEST-00** | Verification | [`.github/workflows/night-raid-ci.yml`](../.github/workflows/night-raid-ci.yml), [`RELEASE_CANDIDATE_CHECKLIST.md`](./RELEASE_CANDIDATE_CHECKLIST.md) | **OPEN (Unverified)** | **Unverified Critical Runtime Behavior:** CI проверяет только `selene`, сборки Rojo и чистые Luau-тесты в Lune (`CI-01`–`CI-03`, `STAT-01`). Ни один runtime-сценарий (`RT-01`–`RT-23`) в Roblox Studio не выполнен. |
| **PROD-01** | Release Config | Roblox Creator Hub, [`RELEASE_CANDIDATE_CHECKLIST.md`](./RELEASE_CANDIDATE_CHECKLIST.md) | **OPEN (Unverified)** | Настройки Experience в Creator Hub (Max Players = `4`, Privacy/Maturity, Permissions, API Access, отсутствие неавторизованных зависимостей) не проверены. |
| **PROD-02** | Release Config | [`DataService.luau`](../NightRaid/src/server/DataService.luau#L15-L21), [`LeaderboardService.luau`](../NightRaid/src/server/LeaderboardService.luau#L35), [`AnalyticsService.luau`](../NightRaid/src/server/AnalyticsService.luau#L13) | **OPEN (Unverified)** | Работа `PlayerProgress_v3`, `WeeklyCash_v2_*` и `GameAnalytics_v1` на закрытом staging/beta-сервере не проверена. |
| **PROD-04** | Release Gate | [`RELEASE_CANDIDATE_CHECKLIST.md`](./RELEASE_CANDIDATE_CHECKLIST.md) | **OPEN (Unverified)** | Ограниченный запуск (Closed Beta / Soft Launch) перед полным публичным релизом не проведён. |

---

## 2. Open Non-Blocking Items (P1–P3)

| ID | Priority | Category | Location | Status | Summary |
|---|---|---|---|---|---|
| **ARCH-01** | **P1** | Architecture | [`init.client.luau`](../NightRaid/src/client/init.client.luau) | **OPEN** | Монолитный клиентский скрипт (>2 700 строк). Намеренно оставлен вне скоупа RC-подготовки. |
| **VIS-03** | **P1** | Visuals | [`MapBuilder.luau`](../NightRaid/src/server/MapBuilder.luau), [`HideoutBuilder.luau`](../NightRaid/src/server/HideoutBuilder.luau) | **OPEN** | Окружение построено из примитивных `Part` без 3D-моделей/`MeshPart` (Phase 5). |
| **PROD-03 / STORE-01** | **P1** | Release Prep | [`STORE_LISTING.md`](../NightRaid/STORE_LISTING.md), [`RELEASE_CANDIDATE_CHECKLIST.md`](./RELEASE_CANDIDATE_CHECKLIST.md) | **OPEN (Unverified)** | Описание в магазине не отражает `[H]` Field Guide, Settings и Hideout Decorations (PR #51–#52); иконка и скриншоты находятся вне репозитория и не сверены на странице игры. |
| **REPO-01** | **P3** | Repo Hygiene | `NightRaid/NightRaidTests.rbxlx` | **OPEN** | В корне `NightRaid/` лежит устаревший бинарник `NightRaidTests.rbxlx` (в production Rojo build не попадает). |

---

## 3. Resolved in Code (Verified in `main` @ `827abf2b`)

### Former P0s — Resolved in Code (Pending `TEST-00` Runtime Confirmation)

| ID | Category | Verified Fix in Current Code | Runtime Check |
|---|---|---|---|
| **DATA-01** | Data Integrity | [`DataService.luau`](../NightRaid/src/server/DataService.luau#L44-L428): серверная таблица `playerStats` зеркалирует `Cash`/`Raids`/`Streak` независимо от `leaderstats`; `DataPersistenceLogic.ResolveStatsSnapshot` использует её при отложенном удалении. | `RT-09`, `RT-13` |
| **GAME-01** | Gameplay Loop | [`init.server.luau`](../NightRaid/src/server/init.server.luau#L325): `InitPlayer` проверяет `RaidProgression.ShouldSpawnInHideout(...)` — поздние игроки спавнятся в Hideout, а не в активный рейд. | `RT-08` |
| **GAME-02** | Gameplay Loop | [`init.server.luau`](../NightRaid/src/server/init.server.luau#L132,L255,L342,L715): `CoopService.ClearDowned(player)` вызывается при сбросе раунда, смерти и выходе игрока. | `RT-03`, `RT-04` |
| **UI-01** | Client UX | [`init.client.luau`](../NightRaid/src/client/init.client.luau) + [`Locale.luau`](../NightRaid/src/shared/Locale.luau): клиент принимает payload от `InventoryUpdated`, резолвит локализованные уведомления через `Locale.Resolve` и показывает тосты. | `RT-19` |

### Former P1s — Resolved in Code

| ID | Category | Verified Fix in Current Code | Runtime Check |
|---|---|---|---|
| **SEC-01** | Security / Perf | [`LeaderboardService.luau`](../NightRaid/src/server/LeaderboardService.luau#L13,L140,L166): добавлен кэш `CACHE_TTL_SECONDS = 30` и rate-limit в `init.server.luau`. | `RT-14`, `PROD-02` |
| **SEC-02** | Security | [`init.server.luau`](../NightRaid/src/server/init.server.luau#L630-L634): прямой вызов `RevivePlayer` отклоняется сервером; удержание 3.0s контролируется через `CoopService` `ProximityPrompt`. | `RT-04` |
| **SEC-03** | Security | [`LootService.luau`](../NightRaid/src/server/LootService.luau#L232-L254): `DropItem` проверяет фазу (`LootPhase`/`ExtractionPhase`), `Eliminated`/`Downed`, rate-limit `0.25s`, NaN/целочисленность и границы инвентаря. | `RT-01` |
| **DATA-02** | Data Integrity | [`DataService.luau`](../NightRaid/src/server/DataService.luau) + `DataPersistenceLogic.ExecuteSaveWithRetry`: добавлены 3 попытки сохранения с backoff и per-player Studio session-only fallback (`PR #52`). | `RT-11`, `RT-12` |
| **DATA-03** | Data Integrity | [`init.server.luau`](../NightRaid/src/server/init.server.luau#L739-L760): `BindToClose` ждёт активные покупки (`WaitForPurchaseCompletion`) и завершение всех отложенных удалений (`DataService.WaitForAllPendingRemovals`). | `RT-10` |
| **GAME-04** | Gameplay Loop | [`RoundController.luau`](../NightRaid/src/server/RoundController.luau#L48,L79,L245,L570): `extractingPlayers` очищается при выходе игрока и в конце раунда. | `RT-06`, `RT-07` |
| **GAME-05** | Gameplay | [`init.server.luau`](../NightRaid/src/server/init.server.luau#L455-L530): `FireTaser` и `ThrowSmoke` работают в `ExtractionPhase`; `FireTaser` поддерживает оглушение `PatrolDog`. | `RT-01`, `RT-20` |
| **GAME-06** | Gameplay | [`MapBuilder.luau`](../NightRaid/src/server/MapBuilder.luau#L404-L415): лазеры проверяют `Eliminated`/`Downed` и направляют урон через `applyPlayerDamage` (учитывая `Downed`). | `RT-03` |
| **AI-01 / AI-02** | NPC AI | [`GuardAI.luau`](../NightRaid/src/server/GuardAI.luau#L3,L447-L649): `Chase` и `Search` используют `PathfindingService` (`NavigateTo`), а не прямолинейный `MoveTo`. | `RT-23` |
| **AI-03** | NPC AI | [`GuardAI.luau`](../NightRaid/src/server/GuardAI.luau#L147,L313,L541): камеры, собаки и охранники игнорируют игроков с `IsDowned == true`. | `RT-03`, `RT-04` |
| **PERF-02** | Performance | [`LearningGuardService.luau`](../NightRaid/src/server/LearningGuardService.luau#L7,L34-L36): утечка `currentRaidPositions` удалена; используется фиксированная сетка `zoneHeatMap` (4×4) с `ResetSession()`. | `RT-01` |
| **VIS-01** | Maps | [`MapBuilder.luau`](../NightRaid/src/server/MapBuilder.luau#L90) + [`MapConfigs.luau`](../NightRaid/src/shared/MapConfigs.luau): `RoofY` настраивается для каждой карты (`Archive`, `Docks` имеют достаточный запас высоты). | `RT-23` |
| **VIS-02** | Hideout | [`init.server.luau`](../NightRaid/src/server/init.server.luau#L283,L318): `GetHideoutData` и `TrophiesUpdated` передают `DataService.GetTrophies(player)`. | `RT-15` |
| **UI-02** | Client UX | [`init.client.luau`](../NightRaid/src/client/init.client.luau#L751-L768): добавлены полоса здоровья и `DownedBanner` с таймером. | `RT-03`, `RT-19` |
| **UI-03** | Localization | [`Locale.luau`](../NightRaid/src/shared/Locale.luau) + [`init.client.luau`](../NightRaid/src/client/init.client.luau): единый словарь EN/RU с live-переключением языка. | `RT-18` |
| **UI-04** | Client UX | [`init.client.luau`](../NightRaid/src/client/init.client.luau#L591): приседания на `[C]`/`[Ctrl]`, Field Guide на `[H]`, Loadout на `[L]`, конфликт `[C]` устранён. | `RT-16` |
| **UI-05** | Client UX | [`init.client.luau`](../NightRaid/src/client/init.client.luau#L1685): добавлены модальные окна **Field Guide** и **Settings** (SFX/Language) + Gamepad-фокус. | `RT-16`, `RT-17`, `RT-21` |
| **ARCH-02** | Architecture | [`init.server.luau`](../NightRaid/src/server/init.server.luau#L636-L699) + [`HideoutBuilder.luau`](../NightRaid/src/server/HideoutBuilder.luau): `BuyHideoutDeco` и `HideoutDecoUpdated` полностью подключены к серверу, клиенту и 3D-декору. | `RT-15` |
| **ARCH-03** | Build Config | [`default.project.json`](../default.project.json#L7-L23): корневой проект Rojo указывает на `NightRaid/src/{shared,server,client}`. | `CI-02` |
| **TEST-01** | Testing | [`TestRunner.server.luau`](../NightRaid/src/tests/TestRunner.server.luau) и [`RaidProgression.spec.luau`](../NightRaid/tests/RaidProgression.spec.luau): тесты приведены в соответствие с актуальной таблицей `NightEvents` (PR #50). | `CI-01`, `CI-03` |
