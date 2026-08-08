# Building a Governed AI Context Layer

**A technical product management case study** · [Eric Lawler](https://www.linkedin.com/in/ericlawler/) · August 2026

> A personal system I designed and operate independently, written up as a case study in technical
> PM thinking:
> problem reframing, architecture under constraint, explicit trade-offs, and a verification
> strategy. Specific identifiers, file IDs, and commit hashes are omitted throughout. The reasoning
> is the point, not the plumbing.

> **Public scope:** This repository contains the case study only. It does not include source
> content, private identifiers, configuration, credentials, or implementation history. It describes
> a personal workflow, not an organizational system or endorsed architecture.

---

## Summary

I built and operate a governed context layer that keeps four independent AI tools, ChatGPT, Claude,
Claude Code, and Codex, aligned on the same source-routing rules and freshness signals. The system
uses hash-based change detection, controlled publication, and separate read-only audit paths.

The system is not a chatbot or a prompt library. It is operational infrastructure for a personal
workflow, with a source of truth, a single automated writer, separate read-only checks, and a
documented recovery path. The publishing path runs unattended and is designed to report defined
failures.

**What it demonstrates:** systems thinking applied to an ambiguous problem, an architecture chosen
under real constraints, explicit trade-offs, and a verification strategy that provides evidence the
system is working as designed.

---

## 1. The problem

I use four AI tools daily, each with its own memory, its own retrieval, and no reliable way to
share state with the others. A decision made inside one chat does not reach the others. This
produces a specific and expensive failure: **an AI tool states a stale fact with total confidence,
and I repeat it to someone who acts on it.**

The naive fix is a shared context document. It fails predictably:

- It goes stale, and nothing tells you it has gone stale.
- It accumulates status, dates, and metrics, becoming a second system of record that silently
  disagrees with the first.
- Maintaining it by hand is work nobody sustains, so it quietly rots into a liability.

The real requirement was not "write a context document." It was: **make it structurally difficult
for any AI tool to state a stale fact as current.**

---

## 2. Constraints I designed around

| Constraint | Consequence for the design |
| --- | --- |
| No provider in this design natively mirrors its private memory into the others | Rejected any design depending on cross-provider sync |
| Tools differ in what they can retrieve | Needed multiple published formats from one payload |
| The cloud runtimes used here cannot read local-only files | Source of truth had to be a git repo reachable from CI |
| I am a PM, not a full-time engineer | Optimized for low maintenance over feature richness |
| Publishing targets are third-party services with no transactional write | Correctness had to be verified after the fact, not assumed from an atomic commit |

That last constraint is the one that shaped section 6. The selected APIs do not provide one
transaction across both documents, so a partial publish is always possible. Rather than
pretend otherwise, the design assumes publishes can half-fail and puts an independent reader
downstream to catch it.

---

## 3. The core architectural decision

> **The hub is not a system of record for current operational facts.**

This is the decision the whole system rests on, and it was counterintuitive enough that I got it
wrong on the first pass. My instinct was to centralize: put status, owners, dates, and metrics in
one shared doc so every tool reads the same numbers.

That instinct creates the exact failure I was trying to prevent. A centralized fact store is stale
the moment the underlying system changes, and it competes with the system that actually knows the
answer.

So the hub became a **routing and freshness layer**. It intentionally avoids owning mutable status,
metrics, owners, and due dates. It does carry routing instructions, freshness stamps, and reviewed
decision summaries. It tells each tool *where the current facts live* and *how fresh its own routing
is*. Every reader is instructed to follow those pointers before stating a current fact.

Facts stay in the systems that own them: a task manager for commitments and due dates, a meeting
tool for meeting-derived context, and the repo for dated project documents. The hub is a map, not
the territory, which keeps it from becoming a competing source of truth.

**Trade-off accepted:** every tool needs one extra hop to get a real answer. In exchange, the layer
is designed to surface defined staleness and parity failures. I took that trade deliberately.

---

## 4. How it works

```
  routing source in the repo           ← the primary document a human edits
              │
              ▼
  CI publisher  (SOLE WRITER)
  · third-party actions pinned to full commit SHAs
  · OIDC workload identity, no long-lived keys
              │
      one stamped payload
   (source · decision-inputs · combined hashes)
              │
      ┌───────┴────────┐
      ▼                ▼
  raw document     native cloud doc
  → ChatGPT        → Claude
      └───────┬────────┘
              ▼
  Offsite read-only watchdog  (configured daily)
  · compares five parity markers across both outputs
  · detects staleness and target read failures
  · silent when clean

  Local 40-check validator  (on demand)
  · checks workspace integrity and control installation
```

### Design choices worth naming

**One writer.** The CI publisher is the only automated process permitted to publish. An earlier
local automation was demoted to read-only monitoring and later retired, rather than left as a
second writer. Two writers to one artifact create an avoidable race condition.

**One payload, two formats.** Both outputs are generated from a single stamped payload, so they
begin from the same content. The selected APIs can still partially fail, so the publisher reads
both targets back and attempts rollback when verification fails. A separate watchdog checks them
again later. Two formats exist because the consuming tools differ in what they retrieve reliably,
which is a capability difference, not a preference.

**Three hashes, not one.** Each publish stamps the source hash, the decision-inputs hash, and a
combined hash. This distinguishes *what* changed, such as a prose edit versus a promoted decision,
instead of only telling me that something did.

**A staleness tripwire inside the document.** The hub instructs its own readers: if the
regeneration date is more than three days old, declare it stale and fall back to the live systems
directly. The document degrades loudly rather than silently.

**Separation of duties.** The daily watchdog is explicitly forbidden from publishing, dispatching
the publisher, editing outputs, or changing permissions. An auditor that can fix things is not an
auditor. When it finds drift, it reports and stops.

**Silence as the success signal.** A clean run produces no output at all. Daily "all good" reports
train you to stop reading them; the alert only means something when it is rare.

---

## 5. A product decision I reversed

The original retrieval rule was: *fetch the hub before answering anything involving status or
dates.*

It was correct and it failed. It cost two or three lookups per question, so I routinely skipped it.
That was worse than no rule because the policy on paper implied a guarantee that behavior was not
delivering.

I rewrote it to two narrow triggers:

1. The answer will be **stated as current fact to someone else**, such as a status update, a commitment,
   a date, an owner, a metric.
2. The working context **predates** the document's last-modified date.

Everything else, including drafting, brainstorming, routine questions, and code work, needs no
fetch.

> **A control that is too expensive to follow is not a control.**

This is the most transferable lesson in the project. I observed my own compliance falling toward
zero and traded theoretical coverage for a rule that I actually follow.

---

## 6. Verification

The part that makes this infrastructure rather than a document:

| Check | What it does |
| --- | --- |
| **Publisher preflight** | Validates the decision ledger, runs the automated test suite, and builds both outputs before any write |
| **Access boundary** | Confirms the publishing identity can reach exactly the intended targets and fails closed on unexpected access |
| **Publish read-back** | Reads each output after writing, compares it with the generated payload, and attempts rollback if verification fails |
| **Offsite watchdog** | On its daily schedule, compares five parity markers across both exact targets and stays silent when healthy |
| **Local 40-check validator** | On demand, checks named instruction invariants, one-copy memory, live paths, freshness, control installation, and ledger schema |
| **Recovery path** | Preserves pre-write backups, supports a human-triggered run of the same cloud workflow, and requires manual recovery if rollback fails |
| **Failure mode** | Reports what broke, which check caught it, and the next safe action. The auditor does not self-heal |

---

## 7. Governance: promoting decisions

Material decisions do not live in chat histories. They move through an explicit, human-approved
step into an append-only ledger backed by immutable recorder files. The publisher renders only
active entries explicitly approved for sharing.

This closes the loop the tooling cannot: a decision made inside one AI conversation has not reached
the others until a human promotes it. Rather than pretend automation solves that, the architecture
names the limit and provides the manual step that bridges it.

---

## 8. Skills demonstrated

| Skill | Where it shows up |
| --- | --- |
| **Problem reframing** | The stated ask was a shared context document. The actual problem was confident staleness. Those lead to different systems |
| **Architecture under constraint** | Chose a routing layer over a fact store, accepting an extra retrieval hop so defined staleness and parity failures can be detected |
| **Security posture** | OIDC workload identity federation instead of long-lived service account keys; third-party CI actions pinned to full commit SHAs, not mutable tags |
| **Operational discipline** | One writer, separate read-only checks, silence as success, and a documented recovery path |
| **Reversing my own decision** | The retrieval policy was mine, it was reasonable, and it did not work. I observed myself skipping it and replaced it |
| **Knowing automation's limits** | This design does not pretend to maintain a dependable two-way mirror across providers. Naming the limit is what makes the rest trustworthy |

---

## 9. Honest limitations

- **A human still gates decision promotion.** This is deliberate because automatic promotion of
  anything said in a chat would be worse, but it is a manual dependency and it can lag.
- **The stale threshold is not prevention.** If publishing stops, the hub can remain stale. After
  three days, readers must reject its freshness claim and fall back to live systems.
- **Connector tokens expire silently** on some surfaces. The watchdog catches the resulting read
  failure, but only on its next run.
- **The controls check structure and parity, not truth.** The 40-check validator verifies named
  workspace invariants; separate publisher and watchdog controls compare publication markers.
  Neither proves that source facts are semantically correct.
- **The auditor is another dependency.** A delayed or missed watchdog run postpones detection, so
  scheduler health remains part of operations.

---

## 10. What I would tell another PM

Most AI context work is prompt engineering. The durable version is closer to data governance:
decide what the source of truth is, permit exactly one writer, stamp every artifact so change is
detectable, audit independently, and design the failure mode to be loud.

**The measure of an AI system is not how good it is when everything works. It is what it does when
the data is stale, and whether you can tell the difference from the outside.**

---

## 11. Validation snapshot

Verified on **August 8, 2026**:

| Area | Result |
| --- | --- |
| **Workspace integrity** | 40 passed, 0 failed, 0 warnings |
| **Automated tests** | 32 passed |
| **Scheduled publisher** | Validation and publication jobs completed successfully; both targets passed read-back verification |
| **Public-scope audit** | No secrets, private identifiers, emails, absolute paths, implementation IDs, commit hashes, or hidden content detected |
| **Typography** | No prohibited dash characters detected |

These results provide dated evidence for implementation structure and publication controls. They do
not prove that source content is semantically correct, and the architecture may evolve after this
snapshot.

---

## 12. Reference patterns

- [OpenID Connect for GitHub Actions and Google Cloud](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-google-cloud-platform)
- [Google Cloud Workload Identity Federation for deployment pipelines](https://docs.cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines)
- [GitHub guidance for securing deployments](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments)
- [Atomic batch updates in the Google Docs API](https://developers.google.com/workspace/docs/api/concepts/request-response#batch_updates)

---

## About

Written by **Eric Lawler**, a technical product manager working on AI-assisted product systems.
If this was useful, or you are solving something similar, I would like to hear about it —
[connect on LinkedIn](https://www.linkedin.com/in/ericlawler/) or start a
[discussion](https://github.com/erlawler/governed-ai-context-layer/discussions).

Copyright 2026 Eric Lawler. Licensed under [CC BY 4.0](LICENSE) — share and adapt with
attribution.

Product names belong to their respective owners. This independent case study is not affiliated
with or endorsed by any named platform provider.
