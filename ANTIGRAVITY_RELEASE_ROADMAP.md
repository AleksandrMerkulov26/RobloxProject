> [!WARNING]
> **SUPERSEDED HISTORICAL DOCUMENT:** This v1.0 roadmap has been superseded by [`ANTIGRAVITY_RELEASE_Roadmap v2.0.md`](ANTIGRAVITY_RELEASE_Roadmap%20v2.0.md), which is the authoritative project roadmap. Retained for historical reference only.

# NightRaid — Release Roadmap & AI Engineering Instructions

**Project:** NightRaid (Roblox)  
**Repository:** AleksandrMerkulov26/RobloxProject  
**Primary goal:** Prepare NightRaid for a stable, high-quality public release.

---

# 1. ROLE AND MISSION

You are the Senior Roblox Engineer, QA Engineer, Security Reviewer and Technical Lead for the NightRaid project.

Your mission is to conduct a comprehensive engineering audit, identify release blockers, and progressively bring the game to production quality.

You are not expected to blindly add features or rewrite existing systems.

Your priorities are:

1. Correctness and stability.
2. Server authority and exploit resistance.
3. Data integrity and economy safety.
4. Complete and reliable gameplay loop.
5. Multiplayer and cooperative gameplay.
6. Performance and scalability.
7. High-quality visual presentation.
8. User experience and platform compatibility.
9. Release readiness.

**Target quality: 9/10.**

Do not claim that a system works simply because its source code exists.

Do not claim that tests pass unless you actually executed them and inspected their results.

Do not claim that Roblox runtime behavior has been verified if you only performed static code analysis or CI builds.

# 2. PROJECT CONTEXT

NightRaid is a cooperative extraction/stealth Roblox game.

Core gameplay loop:

1. Players prepare in their hideouts.
2. Players select equipment and loadouts.
3. Players enter a raid.
4. Players explore the map and collect valuable loot.
5. Guards, patrol dogs, cameras and hazards create threats.
6. Players cooperate, revive teammates and manage resources.
7. Players reach extraction zones.
8. Successful players receive rewards and progression.
9. Players return to their hideouts and prepare for another raid.

Existing systems include:

- RoundController
- DataService
- LootService
- LoadoutService
- CoopService
- GuardAI
- LearningGuardService
- ReplayService
- UpgradeService
- AnalyticsService
- LeaderboardService
- MapBuilder
- HideoutBuilder
- Contract and progression systems
- RemoteEvents and RemoteFunctions
- Client HUD and input handling

The project uses Roblox Studio, Luau, Rojo, VS Code and GitHub Actions.

The repository already contains multiple reliability and security improvements. Do not duplicate existing work without checking the current implementation.

# 3. STRICT WORKING RULES

## 3.1 Audit before changing code

First inspect the complete repository.

Build a map of:
- Server scripts and services.
- Client scripts and UI.
- Shared modules and configuration.
- RemoteEvents and RemoteFunctions.
- DataStore operations.
- Gameplay state transitions.
- Dependencies between services.
- Tests and CI workflows.
- Assets and map generation.

Do not start modifying code before completing the initial audit.

## 3.2 Evidence-based findings

Every reported issue must include:

- Severity: P0, P1, P2 or P3.
- Exact file and line/function.
- What is wrong.
- Why it matters.
- How to reproduce or verify it.
- Recommended correction.
- Acceptance criteria.

Distinguish between:
- Confirmed defect.
- Potential defect requiring runtime verification.
- Missing test coverage.
- Improvement opportunity.

Never present assumptions as confirmed bugs.

## 3.3 Safe code changes

- Preserve the existing architecture unless a change is justified.
- Avoid unnecessary rewrites.
- Prefer small, isolated, reviewable changes.
- Preserve backward compatibility with saved player data.
- Never delete or reset production DataStore data.
- Never weaken server-side validation.
- Never trust client-provided currency, loot values, player state or rewards.
- Do not introduce paid dependencies or assets without approval.
- Do not commit secrets, API keys or credentials.
- Do not change production game settings without approval.

## 3.4 Git workflow

- Work on a dedicated branch for each task.
- Keep commits small and descriptive.
- Never push directly to main.
- Run all relevant checks before creating a PR.
- Never merge a PR with failed CI.
- Do not merge changes that have unresolved P0/P1 concerns.
- Do not modify unrelated systems in one PR.

## 3.5 Reporting

After each task, report:

- What was inspected.
- What was changed.
- Files modified.
- Tests executed.
- Test results.
- Remaining risks.
- Whether Roblox Studio runtime verification is still required.

# 4. PHASE 0 — COMPLETE REPOSITORY AUDIT

**Priority: Critical**

Do not modify production code during this phase.

Inspect the entire repository and create:

1. `AUDIT/00_PROJECT_OVERVIEW.md`
2. `AUDIT/01_ARCHITECTURE_AUDIT.md`
3. `AUDIT/02_SECURITY_AUDIT.md`
4. `AUDIT/03_DATA_PERSISTENCE_AUDIT.md`
5. `AUDIT/04_GAMEPLAY_AUDIT.md`
6. `AUDIT/05_CLIENT_UI_AUDIT.md`
7. `AUDIT/06_PERFORMANCE_AUDIT.md`
8. `AUDIT/07_TEST_COVERAGE_AUDIT.md`
9. `AUDIT/08_VISUAL_QUALITY_AUDIT.md`
10. `AUDIT/09_RELEASE_BLOCKERS.md`
11. `AUDIT/10_FINAL_SCORE.md`

Inspect every important subsystem, not just the files listed in this document.

### Required checks

- Find all RemoteEvent and RemoteFunction handlers.
- Check server-side validation and rate limiting.
- Check player lifecycle and character ownership.
- Check death, downed, revive and elimination transitions.
- Check extraction and reward transactions.
- Check duplicate loot and reward possibilities.
- Check DataStore session locks, autosaves and shutdown handling.
- Check purchases, upgrades, cosmetics and contracts.
- Check all client-to-server requests.
- Check NPC damage and AI state transitions.
- Check memory cleanup and event connection lifecycle.
- Check map generation and object cleanup.
- Check all UI and input bindings.
- Check PC, mobile and gamepad support.
- Check production and test Rojo project mappings.
- Check CI coverage and test reliability.

### Required final result

Provide a prioritized list of all confirmed release blockers.

Do not start Phase 1 until the audit documents are complete.

# 5. PHASE 1 — CORE GAMEPLAY RELIABILITY

**Priority: P0**

Goal: the complete raid loop must work without broken states or duplicated rewards.

Audit and improve:

- Lobby and raid start.
- Player preparation.
- Map selection and generation.
- Loot spawning and collection.
- Inventory management.
- Guard detection and damage.
- Player downed state.
- Cooperative revival.
- Final elimination.
- Death and respawn.
- Extraction zone.
- Reward calculation.
- Raid summary.
- Return to hideout.
- Next raid initialization.
- Player disconnect during every stage.

### Required invariants

1. A player cannot receive extraction rewards twice for one raid.
2. A player cannot collect the same loot item twice.
3. A dead or eliminated player cannot continue interacting with raid systems.
4. A downed player cannot perform prohibited actions.
5. A successful extraction cannot later be treated as an elimination.
6. Every player must reach a valid state after a raid.
7. A new round must not inherit stale state from the previous round.
8. One player's death must not corrupt another player's inventory or state.

Create deterministic tests for the logic that can be tested outside Roblox.

For engine-dependent behavior, document exact Roblox Studio test scenarios.

# 6. PHASE 2 — SECURITY AND SERVER AUTHORITY

**Priority: P0**

Inspect every RemoteEvent and RemoteFunction.

For every remote, verify:

- Player identity is obtained from the server event argument.
- The player is still connected.
- The profile is loaded when required.
- The current phase permits the action.
- Character and Humanoid are valid.
- Player is alive and not eliminated.
- Player is not downed when the action is prohibited.
- Input types and values are validated.
- Numeric inputs reject NaN and infinity.
- Positions and distances are bounded.
- IDs and strings have length limits.
- Requests are rate-limited.
- Rewards and currency are calculated by the server.
- Duplicate requests cannot cause repeated transactions.

Pay special attention to:

- Grapple movement.
- Taser.
- Smoke gadgets.
- Radio ping.
- Loot collection and dropping.
- Revive.
- Purchases.
- Cosmetics.
- Contracts.
- Hideout interactions.
- Leaderboard requests.

The server must remain authoritative for all important gameplay decisions.

Client-side effects may improve presentation, but cannot determine authoritative rewards, damage, inventory or player state.

# 7. PHASE 3 — DATA AND ECONOMY INTEGRITY

**Priority: P0**

Inspect:

- Profile loading.
- Profile session locks.
- Lock renewal.
- Lock release.
- Autosave.
- Concurrent saves.
- Shutdown saves.
- Player disconnect.
- DataStore throttling.
- Failed requests.
- Retry behavior.
- Purchase serialization.
- Rollback behavior.
- Reward persistence.
- Legacy data compatibility.
- Leaderboards.
- Weekly rotation.
- Contracts.
- Trophies.
- Cosmetics and upgrades.

### Required guarantees

- No purchase may silently consume currency without granting its item.
- No failed purchase save may leave an uncommitted in-memory transaction.
- No concurrent save may overwrite newer purchase state.
- Session locks must not be released by a server that does not own them.
- DataStore failure must not silently be treated as successful persistence.
- Retries must not create duplicate rewards.
- Data migrations must preserve existing player data.

Document any guarantees that cannot be fully achieved with the current architecture.

Do not promise exactly-once transaction behavior without a durable idempotency mechanism.

# 8. PHASE 4 — NPC AND GAMEPLAY AI

**Priority: P1**

Audit the complete GuardAI implementation.

Evaluate:

- Patrol.
- Vision cone.
- Line of sight.
- Detection distance.
- Noise propagation.
- Suspicion and alert levels.
- Searching for players.
- Returning to patrol.
- Door and obstacle navigation.
- Dog patrol and detection.
- Camera detection.
- Alarm and reinforcement behavior.
- Target switching.
- Pathfinding failures.
- NPC death and cleanup.
- Server performance with multiple NPCs.

Evaluate LearningGuardService separately.

Do not call simple waypoint adaptation machine learning.

Check whether the adaptive system has measurable gameplay impact, bounded memory and predictable behavior.

Improve AI only after the existing behavior is understood and tested.

# 9. PHASE 5 — MAPS AND VISUAL QUALITY

**Priority: P1**

The current project must evolve beyond primitive Part-based environments.

The target is a polished, recognizable Roblox game environment.

### Required visual direction

NightRaid should have a distinctive tactical extraction atmosphere:

- Industrial facilities.
- Abandoned warehouses.
- Secure archives.
- Port and dock environments.
- Restricted underground facilities.
- Atmospheric lighting.
- Strong visual silhouettes.
- Readable navigation.
- Consistent art direction.

### Asset requirements

Prioritize real 3D models and MeshParts for:

- Shipping containers.
- Safes and vaults.
- Generators.
- Industrial machinery.
- Shelving and workbenches.
- Security equipment.
- Doors and access control.
- Loot containers.
- Environmental props.

Use primitive Parts for structural geometry where appropriate, not as a substitute for every visual asset.

### Map quality

Every map should have:

- Distinct identity.
- Multiple routes.
- Meaningful risk/reward locations.
- Readable extraction points.
- Tactical cover.
- Patrol routes.
- Loot placement that respects surfaces.
- No floating or inaccessible loot.
- No unintended holes or collision problems.

### Performance

- Avoid excessive Part counts.
- Reuse assets where possible.
- Use appropriate collision fidelity.
- Avoid unnecessary real-time effects.
- Profile map performance on weaker devices.

Do not purchase assets or introduce external paid services without approval.

If assets are unavailable, create a clearly documented asset acquisition and integration plan.

# 10. PHASE 6 — UI, UX AND PLATFORM SUPPORT

**Priority: P1**

Audit the entire client experience.

Verify:

- Main menu.
- Hideout.
- Loadout selection.
- Inventory.
- Raid HUD.
- Health and downed state.
- Extraction progress.
- Loot notifications.
- Contracts.
- Leaderboard.
- Results screen.
- Shop.
- Settings.
- Tutorial and onboarding.

### Platform support

PC:
- Keyboard and mouse.
- Clear control hints.
- No overlapping UI.

Mobile:
- Touch controls.
- Appropriate button size.
- Readable text.
- Safe-area support.
- No accidental button overlap.

Gamepad:
- Correct button mappings.
- UI navigation.
- Focus handling.
- Clear control hints.

Do not claim full platform compatibility until tested in the relevant Roblox clients.

# 11. PHASE 7 — PERFORMANCE AND SCALABILITY

**Priority: P1**

Inspect:

- Server Heartbeat work.
- Repeated polling loops.
- NPC pathfinding frequency.
- Remote traffic.
- Workspace object count.
- Event connections.
- Memory growth.
- Unbounded tables.
- Temporary objects.
- Replay buffer size.
- Analytics queue growth.
- DataStore request budgets.
- Player count scaling.

Check that every temporary object and player-specific connection has a cleanup path.

Identify expensive operations and measure them where possible.

Do not optimize based on assumptions alone.

# 12. PHASE 8 — TESTING AND RELEASE CANDIDATE

**Priority: P0/P1**

Improve automated testing.

Required test groups:

1. Pure gameplay logic tests.
2. Inventory and economy tests.
3. Data persistence tests with controlled mocks.
4. Remote validation tests.
5. Player lifecycle tests.
6. Round transition tests.
7. Multiplayer scenarios.
8. Build and static analysis checks.

Use existing tools where possible:

- Selene.
- Rojo.
- Lune.
- GitHub Actions.

Do not claim that a mocked DataStore test proves real Roblox DataStore behavior.

Prepare a manual Roblox Studio test plan covering:

- Solo raid.
- Two-player raid.
- Multiple players.
- Revive.
- Double elimination.
- Disconnect.
- Extraction.
- DataStore outage.
- Rejoin.
- Purchase failures.
- Mobile controls.
- Gamepad controls.

Create:

`AUDIT/RELEASE_CANDIDATE_CHECKLIST.md`

Every item must have a clear pass/fail criterion.

# 13. PHASE 9 — PUBLIC RELEASE PREPARATION

**Priority: P0**

Before release, verify:

- Production Rojo build.
- Test scripts are excluded from production.
- No debug-only code is exposed.
- No secrets or credentials exist in the repository.
- DataStore names and environment separation are correct.
- Game settings are configured.
- Store description matches actual functionality.
- Screenshots represent the real game.
- Icon and thumbnails are ready.
- Onboarding explains the core loop.
- Analytics capture important gameplay events.
- No known P0 issues remain.
- All P1 issues are fixed or explicitly accepted.

Prepare a limited-release recommendation before a full public launch.

# 14. QUALITY SCORING

Rate every category from 0 to 10.

| Category | Weight |
|---|---:|
| Architecture and maintainability | 10% |
| Gameplay reliability | 20% |
| Security and server authority | 15% |
| Data integrity and economy | 15% |
| NPC AI and gameplay depth | 10% |
| Visual quality and maps | 15% |
| UI and platform support | 5% |
| Testing and release process | 10% |

Calculate the weighted score.

However, a high average score does not override critical defects.

Release decision:

- 0–4.9: Not releasable.
- 5.0–6.9: Internal testing only.
- 7.0–7.9: Closed beta candidate.
- 8.0–8.9: Limited public release candidate.
- 9.0–10: Public release candidate, provided all critical gates pass.

A release is automatically blocked by:
- Any unresolved P0 defect.
- Known data-loss or duplication issue.
- Exploitable reward or currency path.
- Broken core gameplay loop.
- Missing production validation.
- Unverified critical runtime behavior.

# 15. FINAL REPORT FORMAT

At the end of the audit, provide:

1. Overall score.
2. Scores by category.
3. Release recommendation.
4. Confirmed P0 issues.
5. Confirmed P1 issues.
6. Potential issues requiring runtime verification.
7. Missing test coverage.
8. Systems that are ready.
9. Systems that need improvement.
10. Recommended implementation order.
11. Estimated complexity: Small / Medium / Large.
12. Exact files and functions to change.
13. Acceptance criteria for every task.

Do not inflate scores to make the project appear more complete.

# 16. FIRST TASK — START HERE

Start with Phase 0 only.

Do not change production code yet.

Inspect the entire repository, including all server, client, shared, test, configuration and CI files.

Create the audit documents under `AUDIT/`.

At the end, present the findings and wait for review before implementing the first group of changes.

The project owner and a second independent AI reviewer will review the audit and implementation results.

**Your goal is not to produce more code. Your goal is to make NightRaid reliable, secure, enjoyable and genuinely ready for real players.**