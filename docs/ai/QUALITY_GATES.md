# NAES Quality Gates

**Status:** Proposed quality policy for owner approval.

## Gate 0 — Task validity

- Task exists in the approved roadmap or an owner-approved issue.
- Acceptance criteria are testable.
- Dependencies and affected systems are identified.
- Scope is small enough for one reviewable PR.
- No duplicate completed task exists.

## Gate 1 — Design review

- Existing implementation and conventions were inspected.
- Smallest safe change is preferred.
- Server remains authoritative for gameplay state, rewards, inventory and interactions.
- Client input is treated as untrusted.
- Persistent-data compatibility and migration risks are assessed.
- No new dependency or duplicated system without justification.

## Gate 2 — Implementation quality

- Changes remain within approved scope.
- Errors and edge cases are handled.
- Tests cover changed behavior, including negative/invalid inputs where applicable.
- No secrets, debug bypasses or test-only behavior leak into production.
- Documentation is updated when behavior or operations change.

## Gate 3 — Automated verification

Run the repository's applicable checks from `NightRaid/`:
- `selene src --allow-warnings`
- `rojo build default.project.json --output <temp-output>`
- `rojo build test.project.json --output <temp-output>`
- `lune run tests/RaidProgression.spec.luau`

CI must pass on the PR head. Record exact results. A check that was not run is `NOT RUN`, not PASS.

## Gate 4 — Independent review

A reviewer that did not implement the change checks:
- correctness and regression risk;
- security and server/client trust boundary;
- data persistence and lifecycle implications;
- test adequacy and false-positive risk;
- maintainability and scope discipline;
- whether the PR actually satisfies acceptance criteria.

Any unresolved critical/high finding blocks approval.

## Gate 5 — Roblox Studio evidence

Required whenever changes affect Roblox engine behavior, physics, replication, UI, ProximityPrompts, multiplayer, DataStore or runtime lifecycle.

Allowed statuses:
- `STUDIO VERIFIED`: executed in Studio on the stated commit with reproducible evidence.
- `NOT TESTED`: no Studio execution evidence.
- `BLOCKED`: test could not be performed, with reason.

Rojo build and Lune results never substitute for Studio verification.

## Gate 6 — Owner and merge

- PR is focused and all required gates are satisfied.
- Owner reviews and explicitly merges.
- No agent may merge to `main` or publish the experience.

## Severity

- **Critical:** data loss, exploit path, unauthorized rewards/state, production outage. Stop promotion.
- **High:** core gameplay broken, major regression or security weakness. Fix before merge.
- **Medium:** material quality or usability defect with workaround. Track and prioritize.
- **Low:** cosmetic or minor maintainability issue. Backlog unless in scope.

## Definition of Done

A task is done only when acceptance criteria are met, required automated checks pass, independent review passes, runtime evidence is honestly classified, documentation is reconciled and the owner has merged the PR.
