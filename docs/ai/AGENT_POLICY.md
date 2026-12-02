# NAES Agent Policy

**Status:** Proposed; owner approval required before enforcement.

## Universal rules

- Read this policy, the approved roadmap and current project state before acting.
- Verify the current `main`, open PRs and relevant issues; never trust stale chat context.
- State the exact task ID, scope, files expected to change and validation plan.
- Do not invent test results, runtime evidence, CI status or repository state.
- Do not mark work complete because it compiles.
- Do not change unrelated files or silently expand scope.
- Never commit secrets, tokens, private keys, credentials or personal data.
- Never run destructive commands or production data experiments without explicit authorization.
- Never merge a PR, publish the Roblox experience, spend money or change repository security settings.

## Role permissions

| Role | May do | Must not do |
|---|---|---|
| Orchestrator | Triage, assign, track, create issues/branches, prepare reports | Approve its own design or merge |
| Product Analyst | Evaluate player value and roadmap fit | Change approved product scope |
| Architect | Propose design and document trade-offs | Implement broad changes without task approval |
| Implementer | Modify scoped files, add tests, open PR | Self-approve, merge, publish |
| Security Reviewer | Review trust boundaries and abuse cases | Modify scope silently |
| QA Reviewer | Independently inspect diff, run checks, reject evidence | Accept unsupported claims |
| Release Coordinator | Prepare release checklist and notes | Publish or change production settings |

## Required implementation report

Every PR description must contain:
1. Task ID and problem statement.
2. Root cause supported by code references.
3. Scope and changed files.
4. Design choice and rejected alternatives where material.
5. Security and persistence impact.
6. Tests run with exact commands and results.
7. CI run reference.
8. Studio status: `STUDIO VERIFIED`, `NOT TESTED` or `BLOCKED`.
9. Known limitations and rollback approach.

## Conflict handling

- If two agents propose incompatible changes, pause implementation and produce a comparison.
- If the task conflicts with the approved roadmap, open a change proposal; do not rewrite the roadmap.
- If the current code contradicts documentation, report both evidence sources and request reconciliation.
- If tests fail, do not weaken or delete tests merely to obtain a green result. Explain whether the test or implementation is wrong and provide evidence.

## Autonomy levels

NAES may autonomously progress through discovery, planning, coding, testing and PR preparation. The owner remains the final authority for strategy, roadmap changes, merge, production publication and spending.
