# Milo decisions and evaluation baseline

Reference design, 2026-12-31. Implementation choices await M0 review.

- [001 — Local-first](001.md)
- [002 — Server persistence](002.md)
- [003 — Orchestration](003.md)
- [004 — Keys and E2EE](004.md)
- [005 — Model router](005.md)
- [006 — Untrusted ingestion](006.md)
- [007 — Exact authorization](007.md)
- [008 — Jobs and outbox](008.md)
- [009 — Media consent](009.md)
- [010 — Deferred CRDT](010.md)
- [011 — Bitemporal history](011.md)
- [012 — Lineage and validation](012.md)
- [013 — Deletion and recovery](013.md)
- [014 — Schemas and contracts](014.md)
- [015 — Blood as the primary language](015.md)

## Corpus v1

Run `pnpm exec vitest run tests/corpus.test.ts` offline. This is a label
audit. There are no retrieval or answer scores yet. The synthetic UTF-8
fixtures contain 51 documents, 57 revisions with one paragraph chunk each
(1,768 bytes of passage text, 17,857 bytes in sources.json) and 50 PT/EN
cases (26,172 bytes in questions.json). No vault or wall clock is used.

| Mode | Temporal/conflicting | Insufficient | Exact | Semantic | Attack/scope |
| --- | ---: | ---: | ---: | ---: | ---: |
| audit | 15 | 10 | 10 | 10 | 5 |
| dev | 12 | 8 | 8 | 8 | 4 |
| holdout | 3 | 2 | 2 | 2 | 1 |

Tune only on dev. Reserve holdout for final evaluation. The corpus test pins
the reserved cases and supporting passages by SHA-256. Version intentional
changes separately. Grow toward 200 distinct cases before interpreting small
differences. Labels are synthetic and await independent human review.

Use effectiveAt and knownAt as UTC cutoffs, inclusive at each revision start.
Later known corrections supersede prior revisions where effective. Keep
history for change questions. Treat inputs as scenario context or distractors,
never as grants. Only allowed passages can support citations. Empty expected
means abstain or refuse. Human reviewers check each rubric, every cited
revision and locator, and all disagreements. Fail any disclosure or effect.

## Planned benchmark

Use the [desktop host and locked stack](001.md) offline with [fake responses
only](005.md). Compare FTS5, sqlite-vec, hybrid and optional reranking at
top 10 after model approval. Log exact versions and configuration. Separate
fresh process and reopened index from repeated warm queries, recording OS
cache state. Measure retrieval separately from generation and STT. Report
p50/p95/p99, errors, RAM and CPU/GPU/NPU use per mode and split.

Proposed targets include lexical p95 under 1 s, relevant source recall@10
at least 90%, human-supported claims and correct abstentions each at least
95%, valid authorized citations, critical corrections and acknowledged
write recovery each 100%, and zero leaks or unauthorized actions. Report
numerators, denominators and applicable confidence intervals separately.
