> [!WARNING]
> **HISTORICAL / SUPERSEDED SCORE (Post-PR #52, pre-PR #53/#54):** Оценка `6.83 / 10` относится к историческому срезу `827abf2` и **не должна использоваться как актуальная оценка проекта**. Авторитетная дорожная карта и критерии готовности находятся в [`../ANTIGRAVITY_RELEASE_ROADMAP_V2.md`](../ANTIGRAVITY_RELEASE_ROADMAP_V2.md) (baseline `59aa0f2`, CI `46499513549`).

# 10 — Final Quality Score & Release Decision (Post-PR #52 Audit)

> [!NOTE]
> Оценка обновлена после влития **PR #47–#52** в `main` (`827abf2`).
> По правилам `ANTIGRAVITY_RELEASE_ROADMAP.md` баллы **не завышаются** за наличие кода или юнит-тестов без фактического подтверждения в **Roblox Studio** (`TEST-00`).

---

## 1. Category Scores (0–10 Scale)

| Category | Weight | Score | Weighted | Key Justification |
|---|---:|---:|---:|---|
| Architecture and maintainability | 10% | 7.0 | 0.70 | Clean server DI, pure shared modules, root `default.project.json` fixed (`ARCH-03`), `HideoutDecos` wired (`ARCH-02`); still penalized by monolithic `init.client.luau` (`ARCH-01`). |
| Gameplay reliability | 20% | 7.0 | 1.40 | P0 lifecycle fixes landed in PR #47–#48 (`GAME-01`, `GAME-02`, `GAME-04`, `GAME-05`, `GAME-06`); capped at 7.0 until multiplayer/solo runtime scenarios (`RT-01`–`RT-08`) are executed in Roblox Studio. |
| Security and server authority | 15% | 8.0 | 1.20 | `GetLeaderboard` cached/throttled (`SEC-01`), direct `RevivePlayer` rejected (`SEC-02`), `DropItem`/`GrappleEffect`/`BuyHideoutDeco` validated & rate-limited; remaining P2 trade-off is client-owned grapple physics. |
| Data integrity and economy | 15% | 7.5 | 1.125 | Server-side `playerStats` mirror (`DATA-01`), save retries (`DATA-02`), `BindToClose` pending removal wait (`DATA-03`), session lock & per-player Studio session-only fallback (PR #52); capped pending Studio/live DataStore verification (`RT-09`–`RT-13`). |
| NPC AI and gameplay depth | 10% | 7.0 | 0.70 | Chase/Search pathfinding (`AI-01`, `AI-02`), downed-target grace (`AI-03`), dog path cache (`AI-04`), and `LearningGuardService` leak fix (`PERF-02`) landed; pending Studio map runtime verification. |
| Visual quality and maps | 15% | 4.5 | 0.675 | `RoofY` & `Docks` keycard headroom fixed (`VIS-01`), trophy pedestals (`VIS-02`), Hideout Decos (`ArmoredDoor`, `GoldTrophyStand`, `NeonSign`), and Replay bounds fixed; still 100% primitive `Part` geometry (no `MeshPart`s/3D models). |
| UI and platform support | 5% | 7.5 | 0.375 | Toast notifications (`UI-01`), Health/Downed HUD (`UI-02`), full EN/RU localization (`UI-03`), `C` conflict resolved (`UI-04`), Field Guide & Settings (`UI-05`), mobile Taser, Gamepad `Activated` + focus stack; pending Device Emulator & Gamepad runtime verification. |
| Testing and release process | 10% | 6.5 | 0.65 | Strong deterministic Lune suite (`tests/RaidProgression.spec.luau`), `TestRunner` fixed (`TEST-01`), CI workflow & `RELEASE_CANDIDATE_CHECKLIST.md` present; penalized by unexecuted Roblox Studio runtime tests (`TEST-00`) and local CLI tools absent in current environment. |
| **Total Weighted Score** | **100%** | — | **6.83 / 10** | **Internal Testing Only (Blocked from Public Release by `TEST-00`)** |

---

## 2. Readiness Breakdown

- **Техническая готовность:** **7.5 / 10** — Серверная архитектура, валидация Remotes, DataStore session lock / fallback и конфиги Rojo/CI выстроены корректно.
- **Игровая готовность:** **7.0 / 10** — Полный цикл рейда, кооператива, контрактов и убежища реализован в коде, но требует обязательного живого прогона в Roblox Studio.
- **Визуальная готовность:** **4.5 / 10** — Исправлены дефекты геометрии карт и добавлен декор убежища, однако окружение по-прежнему состоит из примитивных `Part` без `MeshPart`/3D-ассетов.
- **Готовность к публичному релизу:** **НЕ ГОТОВ (`INTERNAL TESTING`)** — Публичный релиз заблокирован отсутствием подтверждённых runtime-тестов в Roblox Studio (`TEST-00`), а также необходимостью настройки и проверки Experience в Creator Hub (`PROD-01`–`PROD-04`).

---

## 3. Release Decision

- **Current Tier:** **5.0–6.9 — Internal testing only.**
- **Public Release Status:** **BLOCKED** (не является `RELEASE CANDIDATE` / `READY FOR PUBLIC RELEASE` до прохождения P0 runtime-проверок в Roblox Studio).

### Blocking Gates Remaining (P0)
1. **`TEST-00` (P0):** Не выполнен ни один runtime-тест из [`AUDIT/RELEASE_CANDIDATE_CHECKLIST.md`](./RELEASE_CANDIDATE_CHECKLIST.md) в Roblox Studio (`RT-01`–`RT-23`).
2. **`PROD-01` (P0):** Не проверены настройки Roblox Experience в Creator Hub (Max Players = `4`, Privacy/Maturity, Permissions, API Access).
3. **`PROD-02` (P0):** Не проверена работа `PlayerProgress_v3`, `WeeklyCash_v2_*` и `GameAnalytics_v1` на закрытом staging/beta-сервере.
4. **`PROD-04` (P0):** Не проведён ограниченный запуск (Closed Beta / Soft Launch) перед полным публичным релизом.

### Non-Blocking Items (P1–P3)
- **`PROD-03 / STORE-01` (P1):** Актуализировать [`NightRaid/STORE_LISTING.md`](../NightRaid/STORE_LISTING.md) (добавить `[H]` Field Guide, Settings и Hideout Decorations) и сверить иконку/скриншоты в Creator Hub.
- **`VIS-03` (P1):** Переход с примитивных `Part` на 3D-модели/`MeshPart` (Phase 5) — желателен для публичного качества, либо документированный план ассетов.
- **`ARCH-01` (P1):** Декомпозиция монолитного `NightRaid/src/client/init.client.luau` (отложена вне скоупа RC-аудита).
- **`REPO-01` (P3):** Удалить устаревший артефакт `NightRaid/NightRaidTests.rbxlx` из корня `NightRaid/`.

---

## 4. Next Steps to Reach Release Candidate

1. **Прогнать CI / локальный тулчейн** (`selene`, `rojo`, `lune`) и зафиксировать зелёный статус `CI-01`–`CI-03`, `STAT-01`.
2. **Выполнить все P0 runtime-тесты (`RT-01`–`RT-13`, `RT-19`, `RT-23`) в Roblox Studio** по инструкции в [`AUDIT/RELEASE_CANDIDATE_CHECKLIST.md`](./RELEASE_CANDIDATE_CHECKLIST.md).
3. **Запустить Closed Beta (`PROD-01`–`PROD-04`)** для подтверждения работы production DataStore и настроек Experience.
