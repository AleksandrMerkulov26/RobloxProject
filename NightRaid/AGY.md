# NightRaid Architecture & Development Guidelines

> **Canonical Roadmap:** See [`../ANTIGRAVITY_RELEASE_Roadmap v2.0.md`](../ANTIGRAVITY_RELEASE_Roadmap%20v2.0.md) for current release priorities, workflow rules, and security gates.

## Project Structure
NightRaid is a stealth heist-and-extraction game for Roblox managed via Rojo.

```
src/
├── client/
│   └── init.client.luau          -- LocalPlayer HUD, input (grapple, flashlight, smoke, taser), UI modals
├── server/
│   ├── init.server.luau          -- Server bootstrap, player lifecycle, remote handlers
│   ├── Remotes.luau              -- Central registry for all RemoteEvents and RemoteFunctions
│   ├── AnalyticsService.luau     -- Batched session/raid telemetry (skips prod DataStore in Studio)
│   ├── CoopService.luau          -- Downed state, ProximityPrompt revive, shared alert level
│   ├── CosmeticsService.luau     -- Mask & grapple skin purchases and character equipping
│   ├── DataService.luau          -- Player data persistence (session locks, retries, Studio fallback)
│   ├── GuardAI.luau              -- Guard, patrol dog, and camera detection/pathfinding/stun
│   ├── HideoutBuilder.luau       -- Personal underground player hideouts, stations, trophies & decos
│   ├── LeaderboardService.luau   -- Weekly cash leaderboard (cached, skipped in Studio)
│   ├── LearningGuardService.luau -- 4x4 route heatmap for adaptive patrol waypoints
│   ├── LoadoutService.luau       -- Player kits/loadouts selection and validation
│   ├── LootService.luau          -- World loot spawn, inventory sync, drop, fall damage
│   ├── MapBuilder.luau           -- Facility layout & map generation
│   ├── ReplayService.luau        -- 2D tactical replay snapshot buffer
│   ├── RoundController.luau      -- Game loop (Lobby -> Loot -> Extraction) & night events
│   └── UpgradeService.luau       -- Black market upgrades and dealer station logic
├── shared/
│   ├── Config.luau               -- Game timings, initial loadouts, loot tables
│   ├── ContractService.luau      -- Daily contract pool and day rotation
│   ├── CoopLogic.luau            -- Pure revive hold, participant count & coop payout helpers
│   ├── CosmeticsConfig.luau      -- Mask and grapple skin catalog
│   ├── DataPersistenceLogic.luau -- Pure session lock, retry, and Studio fallback policies
│   ├── HideoutDecoConfig.luau    -- Hideout decoration catalog & purchase validation
│   ├── Locale.luau               -- Localization dictionaries & resolver (EN/RU)
│   ├── LootLogic.luau            -- Pure calculation helpers (speed, detection, upgrades, streak)
│   ├── MapConfigs.luau           -- Map definitions (Warehouse, Archive, Docks)
│   ├── NightEvents.luau          -- Raid modifiers & events
│   ├── RaidProgression.luau      -- Pure stats normalization & round outcomes
│   └── ReplayLogic.luau          -- Pure world-to-canvas coordinate projection
└── tests/
    ├── RaidProgressionTests.server.luau -- Studio smoke tests
    └── TestRunner.server.luau           -- Studio test runner (excluded from default.project.json)
```

## Core Rules & Conventions
1. **Never trust the client**:
   - Every `RemoteEvent` and `RemoteFunction` must validate caller identity, player state (alive, not eliminated), current round phase, action cooldowns, and argument types/bounds.
2. **Luau Style**:
   - Use strict typing where practical.
   - Keep module dependencies clean without circular references.
   - Do not mix direct Roblox world manipulation with pure testable logic.
3. **One task per session**:
   - Keep changes modular and verified.
4. **Data Safety**:
   - Guard DataStore against overlapping writes per player.
   - Never overwrite loaded data with defaults upon transient read failures.
