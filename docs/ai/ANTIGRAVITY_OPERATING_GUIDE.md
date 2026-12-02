# NAES — Antigravity Operating Guide

**Status:** Initial operating guide for the Antigravity-native orchestration pilot.  
**Canonical product plan:** `ANTIGRAVITY_RELEASE_ROADMAP_V2.md`

## Why Antigravity

The pilot uses native Antigravity capabilities rather than adding a second orchestration platform or a new paid API provider.

Antigravity supports repository-level custom subagents in `.agents/agents/*.md`, background delegation, isolated Git worktrees, and multi-agent coordination. The repository profiles in this folder are designed for those capabilities.

## One-time setup on Windows

1. Install or update the official Google Antigravity extension in VS Code, or use the standalone Antigravity App.
2. Sign in with the Google account that has the Antigravity entitlement.
3. Open the **Git repository root** for NightRaid — the folder containing `ANTIGRAVITY_RELEASE_ROADMAP_V2.md` and `docs/ai/`. Do not open only the nested Rojo game folder.
4. Reload the VS Code window or restart Antigravity after checking out this branch and merging the agent profiles.
5. Open the agent picker or run `/agents`. Confirm that `naes-orchestrator`, `luau-implementer`, `security-reviewer` and `qa-reviewer` are discovered.

If the custom agents do not appear, first verify that the application is current and the repository root is the active workspace. Do not copy the files into a global profile as a workaround; keep NightRaid roles versioned with the project.

## Normal operating loop

1. Select `naes-orchestrator` as the primary agent.
2. Ask it to run a NAES discovery cycle against the canonical roadmap.
3. It must read the six source-of-truth documents, verify Git state and open PRs, and identify the first eligible incomplete roadmap task.
4. It delegates read-only discovery and design/security review before assigning implementation.
5. Every implementation task uses a separate Git branch/worktree. Never run two writers against the same worktree or overlapping files.
6. A fresh QA reviewer and, where relevant, a security reviewer inspect the resulting diff.
7. The orchestrator prepares a focused PR with evidence. The owner reviews and merges it.

## Choosing the Antigravity coordination mode

- **Subagents:** focused research, architecture review, security review or test review.
- **`/swarm`:** parallel work that splits cleanly into independent files, systems or investigation tracks. Use isolated worktrees for writers.
- **`/boost`:** a difficult, tightly coupled bug or race condition that needs iterative challenge and verification.
- **`/teamwork`:** a multi-milestone effort spanning hours or days. It is available on paid plans and uses a dedicated project directory with its own execution artifacts. Treat those artifacts as execution tracking only; they never replace the canonical NightRaid product roadmap.

Start with subagents and `/swarm`; do not launch a large team for a small task. Model selection is inherited by default so the repository does not hard-code a vendor model or unexpectedly select a more expensive tier.

## First pilot task

The first cycle is **discovery and PR reconciliation**, not immediate code changes:

- Verify current `main` SHA and working-tree state.
- Inspect all open PRs and their overlap with the roadmap.
- In particular, inspect draft PR #27 (`fix/downed-revive-validation`), which contains revive validation and death-lifecycle changes plus temporary `[DeathDebug]` logging. Do not assume it is ready to merge.
- Check current CI evidence for `main`; historical green runs are not current proof.
- Then identify the eligible next task in the canonical roadmap. NR-002 is the first incomplete roadmap task, subject to resolving overlap with existing work.

## Safety boundaries

- Agents may inspect, plan, implement in scoped branches, run approved automated checks and prepare PRs.
- Agents must not merge to `main`, publish the Roblox experience, spend money, change repository security settings or perform destructive production operations.
- The repository's `main` branch currently has no GitHub branch protection. This pilot does not change repository security settings. The owner should decide separately whether to enable required reviews and status checks.
- Studio runtime checks remain explicit. A passing Rojo build, Selene run or Lune test is not a Studio verification.

## References

- Google Antigravity custom subagents: https://antigravity.google/docs/subagents/
- Google Antigravity Swarm and Teamwork: https://antigravity.google/docs/teamwork
- Google Antigravity projects and worktrees: https://antigravity.google/docs/projects/
- Google Antigravity plans and quotas: https://antigravity.google/docs/plans
