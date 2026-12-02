# NightRaid Project State

**Purpose:** Current operational snapshot for AI agents.  
**Updated:** 2026-12-02  
**Repository:** `AleksandrMerkulov26/RobloxProject`  
**Default branch:** `main`

## Verified facts

- Roadmap PR #55, **Docs/consolidated roadmap v2**, is merged.
- PR #55 merge commit: `cfb1f0521e13656770c9177cec43d8db8b77b0fc`.
- Canonical product roadmap: `ANTIGRAVITY_RELEASE_ROADMAP_V2.md`.
- Roadmap records 281 Lune checks, Selene, production Rojo build and test Rojo build in CI.
- Existing maps: Warehouse, Archive and Docks.
- Existing gameplay includes progression, persistence, downed/revive, loot, extraction, replay, analytics and localization.
- Current Studio runtime guide: `AUDIT/STUDIO_RUNTIME_TEST_GUIDE.md`.

## Verification limitations

- The fetched roadmap still contains stale text saying PR #55 is OPEN and awaiting merge. This is a documentation defect; PR metadata confirms it is merged.
- The roadmap's recorded baseline commit and CI run are historical snapshots, not proof of the current HEAD or latest CI.
- CI does not execute Roblox Studio.
- Lune tests do not prove Roblox physics, ProximityPrompt integration, multiplayer replication or production DataStore behavior.
- Studio runtime and staging DataStore acceptance must be evidenced separately.

## Current NAES work

- Branch: `ai/naes-foundation`
- Purpose: introduce governance documents and correct stale roadmap status.
- Status: initial foundation PR in preparation.
- No game runtime code is intended to change in this work.

## Required refresh procedure

Before each autonomous work cycle, the orchestrator must:
1. Resolve the current `main` HEAD SHA.
2. Read the canonical roadmap and this state file.
3. Inspect open issues and PRs relevant to the task.
4. Read the latest CI status for the current baseline.
5. Update this file only with facts verified in that cycle.
6. Preserve unknowns as `UNKNOWN` or `NOT VERIFIED`; never infer them.

## Active release priorities

Follow the task order and gates in `ANTIGRAVITY_RELEASE_ROADMAP_V2.md`. Do not create a competing roadmap. Do not reopen completed work without new evidence.
