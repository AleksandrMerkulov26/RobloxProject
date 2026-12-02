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

## ADR-005 — Defer orchestrator vendor selection

- **Status:** Proposed
- **Decision:** Do not commit to Kilo Code, Antigravity-only orchestration or another external coordinator until a small compatibility and cost evaluation is complete.
- **Reason:** Tool capabilities, integrations, licensing and model access can change.
- **Consequence:** First implement repository governance and a repeatable workflow; then benchmark orchestration options.
