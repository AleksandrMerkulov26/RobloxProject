# RobloxProject (NightRaid)

Основная игра проекта находится в каталоге [NightRaid](NightRaid/). Корневой Rojo-проект — вспомогательная стартовая заготовка; для разработки и сборки используйте конфигурации внутри `NightRaid`.

- **Авторитетная дорожная карта:** [`ANTIGRAVITY_RELEASE_Roadmap v2.0.md`](ANTIGRAVITY_RELEASE_Roadmap%20v2.0.md)
- **Актуальный baseline (`main`):** `59aa0f29980e7d44d957e7bde4c8db14da3a4205`
- **Последний подтверждённый CI (`Validate NightRaid`):** run [`46499513549`](https://github.com/AleksandrMerkulov26/RobloxProject/actions/runs/46499513549) — **Success** (Selene, production Rojo build, test Rojo build, **281** Lune-тест: `281 passed, 0 failed`).

## Требования

- [Roblox Studio](https://www.roblox.com/create)
- [Aftman](https://github.com/LPGhatguy/aftman) — менеджер инструментов проекта (`Rojo 7.7.1`, `Selene 0.32.0` из `NightRaid/aftman.toml`)
- [Rokit](https://github.com/rojo-rbx/rokit) / [Lune](https://github.com/lune-org/lune) — для локального запуска детерминированных Luau-тестов

## Установка инструментов

Откройте терминал в каталоге `NightRaid`:

```bash
cd NightRaid
aftman install
```

## Запуск игры в Roblox Studio

Из каталога `NightRaid` выполните:

```bash
rojo serve default.project.json
```

Подключитесь к серверу через Rojo Plugin в Roblox Studio.

## Автоматические тесты и проверки

### Детерминированные тесты (Lune — `AUTOMATED PASS` в CI)

Набор [`NightRaid/tests/RaidProgression.spec.luau`](NightRaid/tests/RaidProgression.spec.luau) содержит **281 проверку** чистой игровой логики, экономики, персистентности, локализации, границ карт и кооперативных наград:

```bash
cd NightRaid
lune run tests/RaidProgression.spec.luau
```

### Studio-тесты (`test.project.json`)

Smoke-тесты внутри Roblox Studio (`src/tests/TestRunner.server.luau`, `src/tests/RaidProgressionTests.server.luau`) подключаются отдельно от production-сборки:

```bash
cd NightRaid
rojo serve test.project.json
```

После подключения Rojo Plugin запустите игру кнопкой Play и смотрите результат в окне Output.

## Статический анализ Luau

Selene проверяет исходный код на распространённые ошибки и проблемные конструкции без запуска игры:

```bash
cd NightRaid
selene src --allow-warnings
```

Настройки Roblox/Luau находятся в `NightRaid/selene.toml`.

## Сборка файлов place

```bash
cd NightRaid
rojo build default.project.json --output NightRaid.rbxlx
rojo build test.project.json --output NightRaidTests.rbxlx
```

## Границы верификации

GitHub Actions автоматически запускает Selene, обе сборки Rojo и **281 проверку** Lune при изменениях в `NightRaid/**` и при Pull Request в `main`.  
**Важно:** зелёный CI (`AUTOMATED PASS`) не заменяет ручную проверку физики, DataStore и мультиплеера в Roblox Studio (`NOT TESTED` до выполнения `NR-006` и `NR-007` по [`AUDIT/STUDIO_RUNTIME_TEST_GUIDE.md`](AUDIT/STUDIO_RUNTIME_TEST_GUIDE.md)).
