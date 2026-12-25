# Review guide

Pull requests here are reviewed by the subagents in `.claude/agents/review-*.md`.
The `Claude Review` workflow runs the ones the changed paths call for, checks their
findings and posts them as inline comments plus one summary. The loop runs the same
subagents before it opens a PR.

| Reviewer | Runs when the PR changes | Asks |
|---|---|---|
| `review-correctness` | anything | Does the change do what it says without breaking what it touches? |
| `review-blast-radius` | `ansible/**`, `modules/**`, `*.tf`, `configs/**` | If this goes wrong on the one Pi, what breaks in the house, and can the owner get back in remotely? |
| `review-exposure` | `ansible/**`, `modules/**`, `*.tf`, `configs/**`, any docs or example file | Can anyone reach something new? Does a secret or home-network detail land in this public repo? |
| `review-spec` | a head branch starting with `loop/` | Does it meet the task's acceptance criteria, and are its claims backed? |

## Rules reviewers cite

- AGENTS.md "Dependency Flow" (Prometheus CRDs before Loki ServiceMonitors)
- AGENTS.md "Security Configuration" and "Security Considerations" (no privileged
  containers, specific capabilities, opt-in USB)
- AGENTS.md "Service Ports"

## Severity

`🔴 blocking`: a change that can take DNS, SSH or the house's devices down without a
remote way back, data loss, a new exposure, or a secret in the repo.
`🟡 optional`: everything else.

## Merging and when the owner is needed

[.claude/review/merge-policy.md](.claude/review/merge-policy.md) says when a PR needs the owner
and when an agent may merge it. It is shared by every repo and rendered by
`scripts/sync-review-agents.py` in the vault; edit the source, never the copy.

The branch rule on `main` requires `Claude Review`. Renaming a required check, or changing when it
runs, changes what a merge requires. GitHub does not require the other checks, but the merge policy
still wants them green.

Here, "delete or lose data" includes removing a Docker volume or a PVC on the Pi, and "a new way
in" includes a port reachable from another network or VLAN.

### Also needs the owner

Nothing beyond the policy.

## Not worth a comment

`terraform fmt` and YAML style, and anything in code the PR did not change.
Placeholders in docs are intentional.
