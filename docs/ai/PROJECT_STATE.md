# NightRaid Project State

**Purpose:** Current operational snapshot for AI agents.  
**Updated:** 2026-12-02  
**Repository:** `AleksandrMerkulov26/RobloxProject`  
**Default branch:** `main`

## Verified repository baseline

- Current `main` HEAD at refresh: `5d4acf05bf80602910f4cf492daf34383d9576c4`.
- PR #56 (NAES governance foundation) is merged.
- PR #56 merge commit: `5d4acf05bf80602910f4cf492daf34383d9576c4`.
- PR #55 roadmap consolidation is merged at `cfb1f0521e13656770c9177cec43d8db8b77b0fc`.
- Canonical product roadmap: `ANTIGRAVITY_RELEASE_ROADMAP_V2.md`.
- Roadmap records 281 Lune checks, Selene, production Rojo build and test Rojo build in its historical verified CI baseline.
- Existing maps: Warehouse, Archive and Docks.
- Existing gameplay includes progression, persistence, downed/revive, loot, extraction, replay, analytics and localization.
- Current Studio runtime guide: `AUDIT/STUDIO_RUNTIME_TEST_GUIDE.md`.

## Current CI and runtime evidence

- Historical roadmap CI run: `46499513549`, recorded against the earlier baseline `59aa0f29980e7d44d957e7bde4c8db14da3a4205`.
- At this refresh, no push-triggered workflow run or commit status check was returned for current `main` HEAD `5d4acf05bf80602910f4cf492daf34383d9576c4`. Current CI status is therefore **NOT VERIFIED**.
- CI does not execute Roblox Studio.
- Lune tests do not prove Roblox physics, ProximityPrompt integration, multiplayer replication or production DataStore behavior.
- Studio runtime and staging DataStore acceptance must be evidenced separately.

## Open pull requests requiring reconciliation

- PR #27, **Harden downed-player revive validation**, remains OPEN and DRAFT on branch `fix/downed-revive-validation`.
- Its head at refresh is `550d9d1b970c08c873fe2e21e9795237c4bc0554`; its base was behind current `main`.
- The PR contains revive server-validation changes and death-lifecycle changes, plus temporary `[DeathDebug]` logging in `init.server.luau`.
- Do not assume PR #27 is ready to merge. Triage its diff, debug logging, current relevance and overlap with roadmap NR-002 before touching the same systems.
- PR #57 is the current NAES configuration PR; PR #27 is the separate legacy gameplay draft described above.

## NAES implementation

- NAES foundation PR #56 is merged.
- Current implementation branch: `ai/antigravity-naes-agents`.
- PR #57 (Antigravity-native NAES agents) is OPEN for owner review.
- This branch adds Antigravity-native role profiles under `.agents/agents/` and `docs/ai/ANTIGRAVITY_OPERATING_GUIDE.md`.
- Selected orchestration pilot: native Google Antigravity; no external orchestrator or additional paid API provider is introduced.
- No Roblox runtime code is intended to change in this work.

## Repository safety observation

- GitHub reports that `main` currently has branch protection disabled.
- This setup branch does not change repository security settings. Required reviews/status checks must be enabled only after an explicit owner decision.
- Agent instructions are operational guardrails, not a substitute for GitHub branch protection or least-privilege credentials.

## Required refresh procedure

Before each autonomous work cycle, the orchestrator must:
1. Resolve the current `main` HEAD SHA.
2. Read the canonical roadmap and this state file.
3. Inspect open issues and PRs relevant to the task.
4. Read the latest CI status for the current baseline.
5. Update this file only with facts verified in that cycle.
6. Preserve unknowns as `UNKNOWN` or `NOT VERIFIED`; never infer them.

## Active release priorities

Follow the task order and gates in `ANTIGRAVITY_RELEASE_ROADMAP_V2.md`. NR-002 is the first incomplete roadmap task, but reconcile PR #27 before modifying overlapping revive/death-lifecycle code. Do not create a competing roadmap or reopen completed work without new evidence.
