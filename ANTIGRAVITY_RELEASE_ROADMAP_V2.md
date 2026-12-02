# NightRaid — Consolidated Release Roadmap v2.0

**Project:** NightRaid  
**Repository:** AleksandrMerkulov26/RobloxProject  
**Baseline branch:** `main`  
**Baseline commit:** `59aa0f29980e7d44d957e7bde4c8db14da3a4205`  
**Latest verified CI run:** `46499513549`  
**CI status:** Success  
**Automated gameplay checks:** 281 passed, 0 failed  
**Document status:** Authoritative project roadmap (NR-001 PR #55 merged on 2026-11-30)

---

# 1. Product vision

NightRaid is a cooperative stealth-heist and extraction game on Roblox.

Players prepare in their personal hideouts, enter dangerous locations, collect valuable loot, avoid security systems and guards, cooperate, and attempt to extract successfully.

The game is NOT intended to be a conventional shooter.

## Core gameplay pillars

1. **Stealth:** Avoid detection, observe patrols, use distractions and tactical equipment.
2. **Cooperation:** Players help each other, revive teammates and coordinate extraction.
3. **Risk and reward:** Valuable loot creates decisions about how much risk to take.
4. **Progression:** Cash, equipment, upgrades, contracts, trophies and hideout customization provide long-term goals.
5. **Replayability:** Different maps, patrol behavior, loot opportunities and player decisions create varied raids.

## Product scope decisions

- One shared raid per server for the initial release.
- Personal hideouts remain separate.
- PC is the primary release target.
- Existing mobile and gamepad controls must not be broken, but full platform certification is deferred.
- No conventional firearms are required for the initial product identity.
- Taser is a limited tactical tool.
- The adaptive guard currently uses a 4×4 heatmap to influence patrol routes. It must not be described as machine learning.
- Existing progression systems must be audited and improved, not duplicated.

---

# 2. Current project baseline

## Confirmed

- PR #54 is merged into `main`.
- The current baseline is commit `59aa0f2`.
- Latest verified CI run `46499513549` completed successfully.
- CI includes Selene, production Rojo build, test Rojo build and Lune deterministic tests.
- 281 gameplay unit checks passed.
- The project contains three maps: Warehouse, Archive and Docks.
- Progression systems already exist: loadouts, upgrades, cosmetics, daily contracts, trophies, hideout decorations, cash, streaks and weekly leaderboard.
- Data persistence includes session locks, retries, save operations and shutdown handling.
- Downed/revive, loot, extraction, replay, analytics and localization systems exist.
- Mobile and gamepad input code already exists.

## Confirmed limitations

- CI does not execute Roblox Studio.
- Lune tests do not validate Roblox physics, ProximityPrompt integration or real multiplayer behavior.
- Production DataStore behavior under representative load has not been fully validated.
- The client entry point is approximately 2,865 lines. This is a maintainability concern, not automatically a release blocker.
- The root README historically reported 37 tests; NR-001 updates it to 281 checks based on verified CI run `46499513549`.
- Several audit and roadmap documents contain old findings and outdated readiness claims.
- The visual environment is predominantly assembled from primitive Parts. A complete 3D asset pipeline has not been established.

## Important distinction

A successful Rojo build is not proof that the game works in Roblox Studio.

A successful Lune test is not proof that a multiplayer gameplay scenario works.

All future reports must clearly distinguish:

- AUTOMATED PASS
- STUDIO VERIFIED
- NOT TESTED
- BLOCKED

No task may be marked runtime-verified without actual Roblox Studio evidence.

---

# 3. Priority model

| Priority | Meaning |
|---|---|
| P0 | Critical security, data loss or release-blocking defect |
| P1 | Required for a reliable MVP and closed beta |
| P2 | Important product quality improvement |
| P3 | Optional improvement or post-release work |

The project must not accumulate unrelated refactoring while critical gameplay and reliability issues remain unresolved.

---

# 4. Release roadmap

## Phase 0 — Documentation and project baseline

**Priority:** P1  
**Goal:** Establish one authoritative source of truth.

### NR-001 — Consolidate project documentation

Status: COMPLETE — PR #55 merged on 2026-11-30 (`cfb1f0521e13656770c9177cec43d8db8b77b0fc`)

Actions:

- Inspect the current `main` branch.
- Review existing root documentation, `AUDIT/`, `NightRaid/` and `ANTIGRAVITY_RELEASE_ROADMAP.md`.
- Compare findings with the Claude Phase A–D investigation.
- Remove duplicated and contradictory task descriptions.
- Preserve historical audit documents, but clearly mark superseded reports.
- Update the project baseline, commit SHA and CI information.
- Correct the README test count from 37 to 281.
- Document what is automated and what still requires Studio verification.
- Make this document the canonical release roadmap.

Acceptance criteria:

- One authoritative roadmap exists.
- No contradictory task statuses remain in active documentation.
- Historical reports are retained and labeled appropriately.
- All release tasks have IDs, priorities and acceptance criteria.
- No gameplay code is modified in this task.

### NR-001 completion gate

The owner reviewed and merged PR #55. NR-001 is complete.

NR-002 may proceed according to the owner-approved execution sequence.

---

## Phase 1 — Gameplay security and lifecycle reliability

**Priority:** P0/P1  
**Goal:** Ensure that gameplay interactions cannot bypass server validation and that raid state is cleaned up correctly.

### NR-002 — Secure all ProximityPrompt interactions

Priority: P0

Review all server-side ProximityPrompt handlers, including:

- Loot pickup.
- Vault door interaction.
- Keycard pickup.
- Taser pickup.
- Other raid interactions discovered during repository inspection.

Required server-side validation:

1. Player is connected.
2. Character and HumanoidRootPart exist.
3. Player is in the authoritative raid participant roster.
4. Player is in the correct game phase.
5. Player is alive and not eliminated.
6. Player is within the allowed server-measured distance.
7. The object has not already been consumed or claimed.
8. The requested action is valid for the player's current state.

Do not trust client visibility, client distance or prompt activation settings as security controls.

Acceptance criteria:

- All relevant prompt handlers have documented server-side validation.
- Invalid requests are rejected safely.
- Duplicate interactions cannot claim the same unique object.
- Existing revive validation is preserved.
- Automated tests cover extracted pure validation logic where practical.
- Roblox Studio interaction tests are documented separately.

### NR-003 — Centralize raid lifecycle cleanup

Priority: P1

Investigate and implement consistent cleanup for:

- Keycards.
- Tasers.
- Raid-only tools.
- Character and Backpack contents.
- Loot objects.
- Vault interaction state.
- Extraction objects.
- Temporary hazards and other raid-specific world objects.

Required behavior:

- Raid-only equipment must not leak into a later round.
- A player starting a new round must receive only the equipment allowed by the current loadout.
- Old world objects must not remain active after a raid.
- Cleanup must be safe after death, extraction, disconnect and round termination.

Acceptance criteria:

- One clearly documented lifecycle cleanup policy exists.
- Cleanup is idempotent where possible.
- Tests cover repeated cleanup and round transitions.
- No player data or permanent progression is accidentally deleted.

### NR-004 — Implement a voluntary raid Ready system

Priority: P1

Current behavior allows one player to start a shared raid for the server without a ready-check.

Proposed MVP behavior:

1. Players can choose Ready in their hideouts.
2. The first Ready player starts a 10-second countdown.
3. If all eligible players are Ready, the raid can start earlier.
4. Only Ready and eligible players enter the raid roster.
5. Players who are not Ready remain in their hideouts.
6. Late joiners do not enter an already active raid.
7. If nobody remains Ready, the countdown is cancelled.
8. The server remains authoritative over roster membership and phase transitions.

Important:

- Preserve the one-shared-raid-per-server architecture for the MVP.
- Do not introduce parallel raids or matchmaking in this task.
- Avoid allowing nonparticipants to interfere with an active raid.
- Ensure UI states correctly represent participants and nonparticipants.

Acceptance criteria:

- Roster creation is deterministic.
- Nonparticipants cannot use raid-only interactions.
- Late joiners do not become active participants in an existing raid.
- Disconnects during countdown and raid are handled.
- Solo and multiplayer behavior is defined.
- Automated tests cover ready-state transitions.

### NR-005 — Grapple security review

Priority: P1

The client currently performs movement-related work using AlignPosition and AssemblyLinearVelocity, while the server-side GrappleEffect primarily distributes visual effects.

Actions:

- Trace the full grapple lifecycle.
- Determine which movement decisions are client-controlled.
- Check whether a client can move outside intended constraints.
- Evaluate server-side validation and ownership behavior.
- Implement the smallest justified security correction.

Do not rewrite the grapple system without evidence that the current implementation requires it.

Acceptance criteria:

- Security risks are documented with concrete evidence.
- The server validates permitted grapple usage.
- Movement limits and cooldowns cannot be bypassed through ordinary client requests.
- Any change is tested in Roblox Studio.

---

## Phase 2 — Runtime verification and persistence

**Priority:** P1  
**Goal:** Prove that the actual Roblox experience works, not just its pure logic.

### NR-006 — Complete Studio runtime acceptance

Use the existing `AUDIT/STUDIO_RUNTIME_TEST_GUIDE.md` as the starting point.

Update it to match current `main`.

Required scenarios:

**Player lifecycle**
- Join.
- Leave.
- Death.
- Downed state.
- Revive.
- Elimination.
- Respawn.
- Return to hideout.

**Raid lifecycle**
- Start countdown.
- Ready and not-ready players.
- Raid start.
- Extraction.
- Failed extraction.
- Round completion.
- Next round.

**Cooperative gameplay**
- Two players entering together.
- Reviving another player.
- One player disconnecting.
- One player dying while another continues.
- Individual rewards and cooperative rewards.

**Gameplay interactions**
- Loot pickup.
- Inventory limits.
- Keycard pickup.
- Vault interaction.
- Taser usage.
- Guard detection.
- Patrol behavior.
- Extraction interaction.

**World and maps**
- Warehouse.
- Archive.
- Docks.
- Loot placement.
- Hazards.
- Hideout interactions.

**Late join**
- Player joining during an active raid.
- Player remaining outside the active roster.
- Player joining the next raid.

Acceptance criteria:

- Every scenario has PASS, FAIL or NOT TESTED status.
- Critical failures are fixed before release.
- Evidence is recorded for important multiplayer scenarios.
- Tests are performed on the current approved commit.

Testing efficiency rule:

Group related tests into a small number of planned Studio sessions. Do not repeatedly rerun the entire checklist after unrelated documentation or pure-logic changes.

### NR-007 — DataStore staging validation

Priority: P1

Review and validate:

- Session lock acquisition.
- Session lock release.
- Concurrent sessions.
- Retry behavior.
- Save failures.
- Shutdown saving.
- Player disconnect during saving.
- Rejoining after an interrupted session.
- Data compatibility across versions.

Measure DataStore request budgets under representative player load.

Safety requirements:

- Do not run experimental tests against production player data.
- Use an isolated test experience or dedicated staging environment.
- Preserve existing player data compatibility.
- Introduce explicit migrations if the data schema changes.

Acceptance criteria:

- Session lock behavior is demonstrated in staging.
- No known data-loss scenario remains unresolved.
- Retry and failure behavior is documented.
- Shutdown behavior is tested.
- DataStore budgets are measured, not guessed.

---

## Phase 3 — Visual quality and world design

**Priority:** P1/P2  
**Goal:** Make NightRaid look like a finished game rather than a collection of primitive Parts.

### NR-008 — Define the art direction

Priority: P1

Define:

- Visual identity.
- Lighting and color palette.
- Material standards.
- Environmental storytelling.
- Industrial and security prop styles.
- Loot presentation.
- Hideout visual identity.
- UI visual language.

Asset policy:

- Prefer free, properly licensed or owner-provided assets.
- No purchases without explicit owner approval.
- Avoid copying distinctive assets from other Roblox games.

Acceptance criteria:

- A documented art direction exists.
- A small asset standard is defined.
- New assets follow consistent naming and folder conventions.

### NR-009 — Create one polished vertical slice

Priority: P1

Create one fully polished gameplay area in Warehouse and one corresponding hideout station.

Focus on:

- High-quality 3D props.
- Meaningful silhouettes.
- Realistic material variation.
- Consistent lighting.
- Environmental storytelling.
- Readable loot and interaction points.
- Performance-conscious asset design.

Use MeshParts where appropriate.

Do not replace the entire game world before the owner approves the vertical slice.

Acceptance criteria:

- One complete area meets the agreed visual target.
- Gameplay readability is preserved.
- Performance remains acceptable.
- The owner approves the visual direction.

### NR-010 — Apply the approved art kit to all maps

Priority: P2

Apply the approved visual standard to:

- Warehouse.
- Archive.
- Docks.
- Personal hideouts.
- Loot objects.
- Security props.

Acceptance criteria:

- Maps share a consistent visual identity.
- Important gameplay objects are visually recognizable.
- Performance and memory usage remain within acceptable limits.

### NR-011 — Improve loot placement and physics

Priority: P1/P2

Investigate loot spawning above containers, on invalid surfaces or in unintended positions.

Actions:

- Review existing spawn coordinates.
- Test actual surfaces in Studio.
- Consider server-side raycast placement.
- Validate collision and anchoring behavior.
- Ensure loot cannot spawn inside geometry or fall through the map.

Acceptance criteria:

- Loot spawns on intended surfaces.
- No persistent floating or embedded loot.
- Physics behavior is stable in multiplayer.

---

## Phase 4 — Gameplay depth and retention

**Priority:** P2  
**Goal:** Give players reasons to return and improve the identity of NightRaid.

### NR-012 — Validate adaptive guard behavior

Review the existing 4×4 heatmap system.

Actions:

- Verify that only active raid participants contribute to the relevant tracking data.
- Verify that the heatmap affects patrol behavior as intended.
- Prevent hideout and nonparticipant activity from contaminating raid data.
- Validate performance and reset behavior between raids.

Acceptance criteria:

- Only valid raid participant data is used.
- Patrol changes are predictable enough to be fair.
- The system has documented limitations.
- No unsupported machine-learning claims are made.

### NR-013 — Expand threat variety

Priority: P2

Review the existing main guard, patrol dog, cameras and laser hazards.

Introduce additional threat behavior only when it adds meaningful gameplay.

Possible directions:

- Different patrol patterns.
- Security response escalation.
- Coordinated detection.
- Different threat behaviors across maps.

Acceptance criteria:

- Every new threat has a clear gameplay purpose.
- New mechanics are introduced one at a time.
- Performance and difficulty are validated.

### NR-014 — First-raid onboarding

Priority: P2

Create a short, skippable onboarding experience.

Teach:

- How to enter a raid.
- How to avoid detection.
- How to collect loot.
- How to cooperate.
- How to revive.
- How to extract.

Acceptance criteria:

- A new player can understand the core gameplay without external instructions.
- Experienced players can skip onboarding.
- Onboarding does not block normal gameplay.

---

## Phase 5 — UX and platform readiness

**Priority:** P2

### NR-015 — Improve player feedback and UI

Review:

- Raid status.
- Ready countdown.
- Detection warnings.
- Revive status.
- Loot notifications.
- Extraction status.
- Raid summary.
- Progression feedback.
- Localization.

Acceptance criteria:

- Important gameplay events are understandable.
- UI states match authoritative server states.
- Text does not overlap or disappear at supported resolutions.

### NR-016 — Mobile and gamepad runtime validation

Priority: P2/P3

Do not prioritize a full mobile redesign before the PC core is stable.

Actions:

- Verify existing ContextActionService touch controls.
- Verify gamepad bindings.
- Check UI scaling and input conflicts.
- Validate core interactions on supported devices.

Acceptance criteria:

- Core gameplay is usable on each platform being advertised.
- Unsupported functionality is not advertised as supported.

---

## Phase 6 — Performance and telemetry

**Priority:** P1/P2

### NR-017 — Representative performance profiling

Profile a representative multiplayer server.

Measure:

- Server frame time.
- Client FPS.
- Memory usage.
- Physics activity.
- Pathfinding cost.
- RemoteEvent and RemoteFunction usage.
- Prompt interaction load.
- DataStore request budgets.

Acceptance criteria:

- Performance is measured under realistic conditions.
- Bottlenecks are identified.
- Critical performance issues are fixed.
- Results are documented.

### NR-018 — Meaningful gameplay analytics

Review existing AnalyticsService and add missing measurements where justified.

Recommended events:

- Raid started.
- Raid completed.
- Extraction successful.
- Player eliminated.
- Raid duration.
- Map selected.
- First raid completed.
- Onboarding completed.

Acceptance criteria:

- Events are meaningful and consistently defined.
- Analytics do not collect unnecessary personal data.
- Metrics can help identify onboarding and retention problems.

---

## Phase 7 — Release preparation

**Priority:** P1

### NR-019 — Creator Hub and experience configuration

Verify:

- Maximum player count.
- Privacy settings.
- Maturity and content settings.
- API access.
- Permissions.
- Experience ownership.
- DataStore configuration.
- Published place configuration.

Acceptance criteria:

- Production configuration is reviewed.
- No test-only settings remain enabled unintentionally.
- Owner explicitly approves release configuration.

### NR-020 — Closed beta and public release

Prepare:

- Store description.
- Game icon.
- Screenshots.
- Gameplay trailer or short clips.
- Closed beta group.
- Feedback collection.
- Known issues list.
- Rollback plan.

Closed beta acceptance criteria:

- Critical gameplay scenarios pass.
- No unresolved P0 security or data-loss issues.
- DataStore staging validation passes.
- Performance is acceptable.
- Players can understand the core loop.
- Critical feedback is reviewed and addressed.

Public release requires explicit owner approval.

---

# 5. Optional technical improvements

These tasks must not distract from the release-critical roadmap.

### NR-021 — Client code decomposition

Priority: P3

The client entry point is large, but file length alone is not sufficient justification for a refactor.

Only proceed if a concrete problem exists, such as:

- Repeated logic.
- Difficult-to-test state transitions.
- High-risk coupling.
- Frequent merge conflicts.
- A demonstrated maintenance bottleneck.

Preserve behavior and split into focused modules.

### NR-022 — Repository hygiene

Priority: P3

Review:

- Old generated `.rbxlx` artifacts.
- Unused assets.
- Obsolete documentation.
- Line ending inconsistencies.
- Duplicate files.

Important:

- `.rbxlx` is XML text, not a binary format.
- `.rbxl` is binary.
- Do not classify `.rbxlx` as binary in `.gitattributes`.
- Do not mass-normalize line endings without identifying a reproducible problem.
- Remove generated artifacts only after verifying they are not required.

### NR-023 — CI modernization

Priority: P2

Review GitHub Actions warnings about Node.js 20 deprecation and action compatibility.

Update actions deliberately, then verify the complete workflow.

Do not combine unrelated CI changes with gameplay work.

---

# 6. Critical architecture and security rules

These rules apply to every future task.

1. The server is authoritative for player state, raid phases, rewards, inventory and interactions.
2. Never trust client-provided distance, position, damage, reward or participant state.
3. All important RemoteEvent and RemoteFunction inputs must be validated.
4. Rate-limit expensive or abuse-prone requests.
5. Preserve player data compatibility.
6. Do not introduce a new progression system when an equivalent system already exists.
7. Do not introduce parallel raids or matchmaking without explicit architectural approval.
8. Do not allow late joiners to interfere with active raid participants.
9. Use the authoritative raid participant roster for raid-specific tracking and replay.
10. Keep temporary raid objects separate from persistent player data.

Additional findings to address:

- LearningGuardService and ReplayService should use the authoritative participant roster rather than blindly processing every connected player.
- Review per-player throttling and caching for expensive replay and status requests.
- Review how downed-but-not-eliminated players affect cooperative survival and reward calculations. Document the intended policy before changing it.
- Individual player rewards may legitimately differ because of personal loot and payout rules. Do not treat different balances as a defect without evidence.

---

# 7. Mandatory Antigravity development workflow

## Branch policy

- Never work directly on `main`.
- Create a dedicated branch for each task.
- Always branch from the latest approved `main`.
- One focused task per pull request.
- Do not combine unrelated refactoring with the requested task.

## Before coding

Antigravity must:

1. Read this roadmap.
2. Inspect the current repository and relevant source files.
3. Check whether the task has already been completed.
4. Identify dependencies and potential regressions.
5. Propose a short implementation plan.
6. Avoid changing unrelated files.

## During implementation

- Keep changes small and reviewable.
- Prefer existing project architecture.
- Do not duplicate functionality.
- Do not introduce unnecessary dependencies.
- Do not change data schemas without an explicit migration plan.
- Add tests appropriate to the changed behavior.

## Testing requirements

Use:

- Selene for static Luau analysis.
- Rojo for project builds.
- Lune for pure deterministic logic.
- Roblox Studio for engine behavior, physics and multiplayer scenarios.

Never report a Studio runtime test as passed when only Lune or Rojo was executed.

## Pull request requirements

Every PR must include:

1. Task ID.
2. Problem statement.
3. Root cause.
4. Implementation summary.
5. Changed files.
6. Security impact.
7. Data compatibility impact.
8. Tests executed and exact results.
9. CI run link.
10. Studio evidence or `NOT TESTED`.
11. Known limitations.
12. Rollback approach.

## Merge policy

- No automatic merge.
- No automatic release.
- No direct commits to `main`.
- The owner reviews and approves every PR.
- Antigravity must stop after opening a PR and wait for owner approval.

---

# 8. Definition of Done

A task is complete only when:

- The stated problem is addressed.
- The implementation matches the approved scope.
- Relevant automated tests pass.
- CI passes.
- No unrelated changes are included.
- Documentation is updated where necessary.
- Limitations are disclosed.
- The PR is ready for owner review.

A task is not complete merely because the code compiles.

A release phase is not complete merely because its individual PRs have merged. Its acceptance criteria must also be satisfied.

---

# 9. Release gates

## Gate A — Reliable core

Required:

- Secure server-side interactions.
- Correct raid lifecycle cleanup.
- Defined participant and Ready behavior.
- No unresolved critical gameplay security issues.

## Gate B — Runtime verified

Required:

- Studio multiplayer acceptance.
- Death and revive validation.
- Extraction validation.
- Disconnect and late-join validation.
- All three maps checked.

## Gate C — Data and performance

Required:

- DataStore staging validation.
- Session lock validation.
- Representative performance profiling.
- No unresolved critical data-loss issue.

## Gate D — Product quality

Required:

- Approved visual direction.
- One polished vertical slice.
- Clear onboarding.
- Understandable raid feedback.

## Gate E — Release approved

Required:

- Creator Hub configuration reviewed.
- Closed beta completed.
- Critical feedback addressed.
- Store assets ready.
- Rollback plan available.
- Explicit owner approval.

---

# 10. Immediate execution order

The first execution sequence is deliberately narrow:

1. **NR-001:** Consolidate documentation and publish this roadmap.
2. Owner reviews and merges the documentation PR.
3. **NR-002:** Secure ProximityPrompt interactions.
4. **NR-003:** Centralize raid lifecycle cleanup.
5. **NR-004:** Implement the Ready system and participant isolation.
6. **NR-005:** Complete the grapple security review.
7. **NR-006:** Execute the planned Studio runtime acceptance.
8. **NR-007:** Validate DataStore behavior in staging.
9. Continue with the visual vertical slice and remaining release phases.

Do not start all tasks simultaneously.

Do not skip release gates.

Do not reopen already completed tasks without new evidence.

---

# 11. Owner's product principles

NightRaid must become a distinctive, polished cooperative stealth experience rather than another generic Roblox shooter.

The goal is not to maximize the number of systems or the number of commits.

The goal is to deliver a stable, understandable, visually compelling game that players want to return to.

**Quality over quantity. Evidence over assumptions. Small PRs over massive rewrites. Release readiness over endless development.**