# NAES — NightRaid AI Engineering System

**Status:** Proposed architecture, pending owner approval    
**Scope:** Development workflow and repository governance; does not change game runtime architecture.

## Mission

Build a model-agnostic, evidence-driven AI engineering team that can inspect, plan, implement, test and prepare NightRaid changes with minimal owner intervention while preserving owner control over strategy, merges and releases.

## Operating principles

1. **Repository is the source of truth.** Chat history and agent memory are advisory only.
2. **One approved roadmap.** `ANTIGRAVITY_RELEASE_ROADMAP_V2.md` remains the product roadmap until the owner approves a replacement.
3. **Evidence before status.** Every claim links to code, a test, a CI run or Studio evidence.
4. **Independent quality review.** The implementing agent cannot approve its own work.
5. **Small isolated changes.** One task, one branch, one focused PR.
6. **Fail closed.** Missing context, failed checks or conflicting state stops promotion.
7. **Model independence.** Roles are capabilities, not permanently assigned model vendors.
8. **Quality over throughput.** No metric rewards lines of code, number of agents or raw PR count.

## Logical components

- **Orchestrator:** reads state, selects the next eligible task, assigns roles, tracks runs and reports blockers.
- **Product Analyst:** checks player value, scope and roadmap alignment.
- **Architect:** inspects dependencies and proposes the smallest safe design.
- **Implementer:** changes code only within an approved task scope.
- **Security Reviewer:** checks server authority, trust boundaries, abuse cases and data safety.
- **QA Reviewer:** independently reviews tests and acceptance evidence.
- **Release Coordinator:** prepares PR metadata and release notes; cannot merge or publish.
- **Evidence Store:** GitHub issues, PRs, CI artifacts and versioned docs.

A single model may perform multiple roles in separate, clearly identified review passes. Critical review must use a fresh context and must not rely solely on the implementer's self-assessment.

## Task lifecycle

`DISCOVERED → TRIAGED → DESIGN_REVIEW → APPROVED_FOR_IMPLEMENTATION → IMPLEMENTING → AUTOMATED_CHECKS → INDEPENDENT_REVIEW → PR_READY → OWNER_APPROVAL → MERGED → STATE_RECONCILED`

Any failed gate moves the task to `BLOCKED` or back to the responsible stage with a recorded reason. The orchestrator must never silently skip a stage.

## Execution isolation

- Each task gets a dedicated branch and preferably a dedicated Git worktree.
- Two agents must never write to the same worktree concurrently.
- Shared files and overlapping file ownership are serialized.
- Roblox Studio runtime testing uses a designated integration worktree, not an arbitrary agent worktree.
- Generated artifacts and credentials are excluded from commits unless explicitly required.

## Source-of-truth hierarchy

1. Current GitHub `main` and merged code.
2. Current approved roadmap and accepted architecture decisions.
3. Open issues and PRs for in-flight work.
4. CI and test evidence.
5. Agent reports and chat summaries.

If sources conflict, stop and report the discrepancy; do not invent a reconciliation.

## Automation boundaries

**Autonomous:** repository inspection, task discovery, draft plans, issue creation, branch/worktree creation, implementation, automated tests, independent review, PR creation, documentation proposals and status reports.

**Owner approval required:** roadmap/strategy changes, architecture decisions that alter product scope or persistent data, merging to `main`, production publishing, spending, secrets/permissions changes and destructive operations.

## Initial implementation strategy

Use repository-native governance together with the native Google Antigravity agent runtime. Keep role definitions under `.agents/agents/`, use isolated Git worktrees for parallel writers, and retain GitHub branches/PRs/CI as the durable evidence trail. Begin with a small pilot using subagents and `/swarm`; introduce no external orchestrator or additional paid API provider unless the pilot demonstrates a concrete unmet requirement.

## Success measures

- Every task has traceable acceptance criteria and evidence.
- No unauthorized merge, publish, spend or destructive action.
- Regression rate and escaped defects trend downward.
- Runtime verification is distinguished from pure-logic tests.
- Owner time is spent on product decisions, not copying context between agents.
