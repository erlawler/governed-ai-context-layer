# Governed AI Context Layer agent guide

This public repository contains a technical product management case study. Keep edits focused on what a reader can learn from the design, evidence and limitations.

## Boundaries

- Keep source documents, private identifiers, implementation history, live settings and credentials out of this repository. Preserve existing public attribution.
- The publisher, watchdog and local validator described in the case study run elsewhere. Do not try to reproduce them, connect to their targets or trigger a live check.
- Keep the August 2026 results dated. Distinguish checks on structure and consistency from verification of the underlying facts. A documentation edit cannot establish current operational health.

## Map and paired changes

| When changing | Also check |
| --- | --- |
| The routing rules in [README.md](README.md) | Compare sections 3 and 5 with the limitations in section 9. Keep mutable facts in their source systems. |
| The diagram or publishing controls | Reconcile sections 4, 6 and 7. Preserve one automated writer, read-only audits and human approval of decisions. |
| Public scope or reporting instructions | Check [SECURITY.md](SECURITY.md) and the credential exclusions in `.gitignore`. Keep vulnerability reports private. |
| Attribution or reuse language | Check the [CC BY 4.0 license](LICENSE) and the README's About section. Preserve the independent project disclaimer. |

## Cloud sessions

In a new session, confirm this repository and the intended branch before editing. For a review, compare the full commit with the current pull request head. Use the exact base shown by GitHub. For new work, start from the latest `main`.

- Run `bash scripts/cloud-check.sh --setup` from the root to prepare a trusted checkout without running the suite.
- Run `bash scripts/cloud-check.sh` for the checks below. It stops on the first failure. Keep the output and commit ID in the PR handoff.
- For a read-only handoff, use `/cloud-handoff` in Claude Code or `$cloud-handoff` in Codex. If the command is missing, read [the shared instructions](.agents/skills/cloud-handoff/SKILL.md) directly. Never run the suite as part of that read-only report.

## Checks

The [documentation check](scripts/cloud-check.sh) uses Python 3 to verify the case study title, license and local file links in the three Markdown documents. It skips external URLs and page anchors. No dependencies, service access or application test suite are required.

Read the changed sections together. Check that headings, tables and the diagram still agree. Use plain language and avoid em and en dashes in new text.

## Working together

- At the start of a cloud session, read this file explicitly. Review open pull requests and check the shared agent memory for an active claim on this task. Record your own claim before changing anything. If access is missing or the work is claimed, pause and coordinate with the owner.
- Start from the current `main`. Use `codex/<topic>` for Codex or `claude/<topic>` for Claude. Leave the other agent's branch alone. Preserve uncommitted work and never force push.
- Keep instructions here. Store shared skills in `.agents/skills/<name>/` and use a relative symlink at `.claude/skills/<name>` pointing to `../../.agents/skills/<name>`. Do not maintain a second guide or duplicate a skill.
- Review the diff for private data and credentials before pushing. Stop if you find either and report only the filename to the owner. Keep private links and account details out of the PR.
- Push the topic branch and verify the remote commit. Hand off through a pull request with the reason, changes, checks and results, and remaining work. Close the claim when finished.
- Get explicit approval for each merge, publication, deployment, secret, schedule or access change. Only a commit on `main` may be published.
