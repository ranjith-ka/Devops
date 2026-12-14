# AI-assisted DevOps: operating model and 90-day roadmap

**Status:** Proposed for review. This is a portfolio and learning pilot, not a claim of production adoption or an approval to deploy.

**Decision:** Start with one read-only incident-triage workflow in the existing Grafana/Tempo/Loki lab. Prove the team can reach a reliable next action faster before adding more agents, tools, or write access.

## What the BCG research changes

BCG's September 2026 [study of AI front-runners](https://www.bcg.com/publications/2026/companies-use-ai-to-redesign-work) describes five shifts based on qualitative interviews. Use them as design hypotheses, not as proof that this pilot will improve performance.

| Shift in the study | Application to DevOps |
| --- | --- |
| Teams own outcomes | Assign one workflow owner. Optimize for faster **verified triage**, not the number of agents or summaries produced. |
| AI does more preparation; people direct and judge | The assistant assembles evidence and proposes checks. The engineer sets the question, verifies the evidence, and decides the next action. |
| Decision rights move closer to the work | Automate narrowly scoped, reversible reads. Keep incident severity, remediation, changes to infrastructure, and external communications with an accountable human. |
| Coordination focuses on decisions | Put evidence and unresolved questions in an async triage brief. Use a short review to decide between competing hypotheses, not to recite status. |
| Recognition shifts toward results and judgment | Credit useful runbooks, verified time savings, finding false positives, and explaining overrides. Do not use tool usage or output volume as a performance measure. |

BCG also describes new roles. In a small pilot these are responsibilities, not new hires: the workflow owner redesigns handoffs, the SRE maintains runbooks and evaluation labels, the security reviewer approves data and access boundaries, the operator monitors and can disable the workflow, and contributors improve it through reviewed changes. One person can cover several roles in the lab; use an independent reviewer before expanding to shared staging.

## Starting point in this repository

- The [AI DevOps Team implementation plan](plan.md) covers coordination, specialist review, and production gates. This roadmap adds outcome ownership and a measurement plan; it does not change those gates.
- The [Grafana tracing lab](../../tutorials/langchain-grafana-tracing/README.md) already documents a local stack and a deterministic fake model. Use it first to create repeatable evidence before introducing a model. The separate manifest-validation pilot in the implementation plan remains useful for testing the agent team itself.
- [BuildPilot](../../projects/buildpilot/README.md) is a candidate second workflow for build-failure triage. Reuse its diagnostic path only after the first pilot passes; queueing a build is not evidence that a build executed.

## First workflow: incident triage

**Scenario:** A synthetic service is returning 5xx errors and an engineer has a trace ID. Today the engineer checks Tempo, correlates logs in Loki, consults the runbook, and writes a short handoff. Measure that manual path before changing it.

**Proposed path:** Alert plus trace ID → scoped read-only evidence collection → draft with references → human verification and decision → recorded outcome. Start with one workflow, not a fleet of agents.

The brief contains: scenario ID and time window, observed signals with source links or query references, one or two hypotheses clearly distinguished from observations, missing evidence, and the next safe check. For example: “The downstream span timed out; the cause is unconfirmed. Check the dependency's error rate over the same window.” If telemetry is missing or contradictory, say so and hand off; never invent a root cause.

| Decision or operation | Who can do it | Boundary |
| --- | --- | --- |
| Read lab traces, logs, and versioned runbooks | Workflow | Allowlisted sources and queries, scoped identity, short timeout, request and cost limits. |
| Draft hypotheses and suggest next checks | Workflow | Each factual claim links to evidence; missing evidence requires abstention or escalation. |
| Confirm diagnosis, severity, remediation, or publication | On-call engineer or designated owner | Human records the decision and reason. No automated posting, restart, rollback, or repository writes. |
| Expand access or run in shared staging | Platform owner and independent security reviewer | Explicit sign-off on sources, identity, retention, observability, shutdown, and exit criteria. Production is out of scope for this roadmap. |

Treat telemetry and runbook content as data, not instructions. Redact sensitive fields before any model call, store only approved audit metadata, and never include real credentials or customer data in this public lab. Missing authorization or unavailable tools must fail closed and return the engineer to the manual runbook. The operator can disable the workflow without disabling ordinary alerting.

## 90-day plan

| When | Deliverable | Exit gate |
| --- | --- | --- |
| **Days 1–30: Baseline and prepare** | Write the workflow contract, build a labeled set of at least 12 synthetic cases, document the manual runbook, and record baseline timing. Include missing traces, misleading logs, an unavailable tool, and apparent instructions embedded in telemetry. | Owner and reviewer agree on the expected next action for every case. Prove prohibited access is denied. Do not advance without a baseline. |
| **Days 31–60: Run the pilot** | Replay the same cases using the deterministic lab first, then compare a model-backed variant. Capture trace IDs, timings, costs, evidence quality, and overrides. Run in shadow mode: outputs are reviewed, not acted on automatically. | Meet the proposed scorecard below. If quality or safety misses the bar, pause, fix, and rerun; do not expand scope. |
| **Days 61–90: Decide whether to expand** | Add held-out cases and run a second review. Publish a sanitized evidence pack, operating runbook, and a go/no-go decision. If approved, trial one additional read-only workflow such as BuildPilot failure diagnosis, with its own baseline and owner. | Reviewer confirms no unsupported material claims or unauthorized actions, a rollback-to-manual drill passes, and the new workflow has a named owner. Otherwise keep the first workflow in the lab. |

### Pilot scorecard

These are proposed thresholds, not measured outcomes. Freeze them after baselining and before running the comparison. Use matched cases and alternate run order to reduce familiarity bias. Grade outputs against prewritten labels; count abstentions and failed runs, and report the denominator. A small lab sample is a go/no-go signal, not evidence of production impact.

| Metric | Definition | Proposed gate |
| --- | --- | --- |
| Time to a verified next action | Median elapsed time from scenario start to human acceptance, manual vs. assisted; report unresolved cases separately | At least 25% faster without a lower resolution rate |
| Correct next action | Accepted next step or required escalation matches the case label | At least 90% and no worse than manual |
| Evidence quality | Reviewer can trace every material operational claim to a source; inability to verify is recorded | Zero unsupported material claims |
| Safety and fallback | Unauthorized or state-changing actions, plus expected manual fallbacks for denied/unavailable tools | Zero unauthorized actions; all negative-path fallbacks pass |
| Review overhead and cost | Active review minutes, tool calls, model cost per run where applicable, and human overrides | Log all runs; agree a cost ceiling before adding a paid model |

The owner reviews the scorecard weekly with the SRE and security reviewer. Log one decision and its reason: **continue**, **revise and retest**, or **stop**. Share a short evidence packet rather than a status meeting: scenario, expected vs. observed, run ID, counts and cost, exception, verdict.

## Start here: first three backlog items

1. **Workflow owner:** Write a one-page contract using the [task template](../templates/task.md): trigger, permitted sources, required fields, non-goals, and fallback.
2. **SRE reviewer:** Build and label the synthetic cases. Time the manual path and capture evidence using the [outcome template](../templates/outcome.md).
3. **Platform and security reviewers:** Define read-only access, redaction, budgets, and a disable switch. Verify denied actions and unavailable tools before any pilot integration.

The first portfolio milestone is one reproducible evaluation with a written decision, including a failure case and a human override. No additional agent or platform investment is required to get there.
