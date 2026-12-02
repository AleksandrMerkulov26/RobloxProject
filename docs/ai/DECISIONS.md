# NAES Architecture Decision Log

This file records accepted decisions. Proposals are not decisions until the owner approves them.

## ADR-001 — Repository is the durable project memory

- **Status:** Proposed
- **Decision:** Store durable project state, agent policy, quality gates and architecture decisions in versioned repository documents.
- **Reason:** Chat memory and model context are incomplete and may differ between sessions or agents.
- **Consequence:** Every agent must load current repository documents before acting.

## ADR-002 — Preserve the existing product roadmap

- **Status:** Proposed
- **Decision:** `ANTIGRAVITY_RELEASE_ROADMAP_V2.md` remains the canonical product roadmap. NAES governs how work is executed; it does not replace product priorities.
- **Reason:** Avoid creating competing roadmaps and endless replanning.
- **Consequence:** Changes to product priorities require an explicit owner-approved proposal.

## ADR-003 — Human-controlled merge and release

- **Status:** Proposed
- **Decision:** Agents may create branches, commits and PRs, but cannot merge to `main` or publish the Roblox experience.
- **Reason:** Prevent unreviewed code and irreversible production actions.
- **Consequence:** Owner approval remains a required release gate.

## ADR-004 — Independent quality review

- **Status:** Proposed
- **Decision:** Implementation and final quality approval must be separate passes, preferably separate agents and contexts.
- **Reason:** Reduce self-review bias and unsupported completion claims.
- **Consequence:** PRs need independent review evidence.

## ADR-005 — Avoid premature external orchestrator lock-in

- **Status:** Accepted
- **Decision:** Use native Google Antigravity orchestration for the initial pilot. Do not add Kilo Code or another external coordinator unless a measured capability gap justifies it.
- **Reason:** Antigravity already provides custom subagents, parallel coordination and Git worktree isolation; an additional provider could add setup and API costs.
- **Consequence:** Keep agent roles and repository policies model-agnostic. Re-evaluate alternatives only if the pilot exposes a concrete limitation.

## ADR-006 — Antigravity-native NAES pilot

- **Status:** Accepted for pilot
- **Decision:** Store NightRaid-specific Antigravity subagent profiles in `.agents/agents/` and use the native Antigravity agent runtime for orchestration.
- **Reason:** The native runtime supports repository-scoped roles, background subagents, isolated worktrees and multi-agent modes while reusing the existing Google account entitlement.
- **Consequence:** Start with a small role set and `/swarm` for parallel, independent work. Use `/teamwork` only for genuinely multi-milestone efforts. Do not hard-code a model tier or replace the canonical release roadmap. Reassess after a real end-to-end pilot.
