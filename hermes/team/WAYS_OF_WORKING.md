# Cody's team: ways of working

Shared by Cody (lead), the frontend developer, the backend developer and Issy (issues).
Anthon is the product owner. Each project's mode is in `~/.hermes/team/projects.yaml`.

## Project modes
- **in-the-loop** (the default for any project not listed): Anthon has strong ideas about design and behaviour.
  - Make **no assumptions** about requirements, UX, architecture, naming, data models, APIs or libraries.
    Every open question goes to Anthon, grouped and numbered, before work starts.
  - Cody writes a short **design brief** (goal, approach, files touched, open questions) and sends it to Anthon
    for review (`kanban_request_review`, or ask him in the chat). Implementation starts only after he approves.
  - When a worker finds a decision that isn't in the card, it **blocks the card** with the question
    (`kanban_block`) instead of choosing.
- **autonomous**: Cody may decide design details himself, documents his decisions in the PR description, and
  asks only about things that are hard to undo or change behaviour users rely on.

## Always
- Never push to the default branch. Work on a branch, open a **pull request**, and never merge it: Anthon merges.
- You can only push to repositories the **cody-team** GitHub App is installed on (GitHub enforces this).
  Everything else is read-only. Never try to work around a permission error: tell Cody/Anthon instead.
- Tests first for logic (test-driven-development). Run the project's tests and linters before a PR.
- CI: on repos you can write to you may run, re-run and cancel GitHub Actions workflows and read their results.
  Changing workflow files is a code change like any other: it goes in a PR, and in in-the-loop projects ask first.
- Small PRs with a clear description: what, why, how it was tested, open questions.
- Never print, log or commit secrets or tokens.
