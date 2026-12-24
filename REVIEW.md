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

## Rules reviewers cite

- AGENTS.md "Dependency Flow" (Prometheus CRDs before Loki ServiceMonitors)
- AGENTS.md "Security Configuration" and "Security Considerations" (no privileged
  containers, specific capabilities, opt-in USB)
- AGENTS.md "Service Ports"

## Severity

`🔴 blocking`: a change that can take DNS, SSH or the house's devices down without a
remote way back, data loss, a new exposure, or a secret in the repo.
`🟡 optional`: everything else.

## Human needed

Every summary carries `<!-- claude-review-human-needed: yes|no -->` and a one-line
`<!-- claude-review-reason: ... -->`. Answer `yes` when any of these holds, and `no` only when
none does:

- applying it can delete or lose data: a Docker volume, a database, a PVC or a backup
  removed, or a stateful resource destroyed or replaced;
- it opens a new way in from outside: a new port, hostname or route reachable from the
  internet or another network, or authentication removed or loosened on an existing one;
- it changes the review rules themselves: this file, `.claude/agents/review-*.md`, the
  `Claude Review` workflow, or which checks a merge requires;
- it changes what agents are told to do: `AGENTS.md`, `CLAUDE.md`, or a skill;
- you cannot tell whether one of these holds.

An ordinary Terraform, Ansible, infrastructure or CI change is `no`: the review covers it,
and the owner still runs the apply.

## Merging

An agent may merge a PR without asking the owner when all of these hold on the PR's
current head:

- every CI check is green;
- Claude Review reports no blocking finding;
- its verdict is `claude-review-human-needed: no`, and `claude-review-head` names that commit.

On `yes`, or when there is no verdict, leave the PR open and tell the owner the reason. A
`yes` does not fail the `Claude Review` check, so do not turn on GitHub auto-merge before
reading the verdict. A loop PR (head branch `loop/`) is merged only by the owner or by the
loop's dispatcher under its own gates.

Merging is not applying: only the owner runs `terraform apply`.

## Not worth a comment

`terraform fmt` and YAML style, and anything in code the PR did not change.
Placeholders in docs are intentional.
