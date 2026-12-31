# Milo repository instructions

## Project language

English is the canonical written language of this repository and the default
language of Milo's interface. This is a natural-language convention, not
a change to the project's Blood-first programming language decision.

- Write project-authored README files, technical documentation, plans,
  architecture decisions (ADRs), comments, examples, new identifiers,
  command help, logs, diagnostics and built-in UI messages in English.
- Use English for commit subjects and bodies, pull requests, issue templates,
  review comments, changelogs and release notes. Follow these conventions
  even when a task is assigned in another language.
- Keep newly authored default UI strings in English (HTML `lang="en"`).
  Add additional locales through explicit localization resources and test them;
  do not silently switch default copy or conflate locale with user identity.
- Before submitting a change, review its diff for non-English project-authored
  prose, update affected assertions and smoke checks, and document deliberate
  multilingual exceptions. See [CONTRIBUTING.md](CONTRIBUTING.md).

## Exceptions and compatibility

- Preserve user-entered content, imported documents and source quotations in
  their original language. Milo must support multilingual retrieval and
  responses appropriate to the user's requested language.
- Preserve multilingual evaluation, UTF-8 and IME fixtures intentionally. In
  particular, do not translate the frozen bilingual corpus in `tests/fixtures/`
  or the synthetic editor strings in `native/desktop/editor_tests.blood`
  and the corresponding assertions. They are test data, not project prose.
- Preserve proper names, paths, protocols, published schema and API names,
  persisted identifiers, dependency metadata, generated artifacts and
  third-party license terms that have compatibility or legal meaning.
  Do not rewrite Git history or change already-published interfaces merely
  to translate them. Use a separate reviewed compatibility change if needed.
- Human-language checks do not replace tests, security reviews, privacy rules,
  or approval of actions affecting real users. Keep existing synthetic-only
  constraints in force.
