---
name: rd-handoff
description: Compact the current conversation into a handoff document for another agent to pick up.
argument-hint: "What will the next session be used for?"
disable-model-invocation: true
---

Write a handoff document summarising the current conversation so a fresh agent can continue the work. Save it as `.claude/handoffs/<branch>.md` (slashes become `-`; gitignored, overwrite an older one).

Include a "suggested skills" section in the document, naming which skills the next agent should call the Skill tool for.

Do not duplicate content already captured in other artifacts (specs, plans, ADRs, issues, commits, diffs, CLAUDE.md, memory). Reference them by path or URL instead.

If the user passed arguments, treat them as a description of what the next session will focus on and tailor the doc accordingly.

Also:
- Before writing, list any lesson every future session needs (a gotcha for CLAUDE.md, a preference for memory, a design decision for `docs/project/decisions.md`) and add it only if the user says yes.
- Take the branch, commits, pushed/merged state and uncommitted files from git, not memory. Say tests pass only if they ran after the last change. Name the leftover files not to commit instead of summarising them.
- Sections: where it stands, decided with the user, next steps (up to the next point needing the user's OK), open questions. Under about 60 lines; no emails or tokens.
- End by giving the user the path and a one-line prompt to start the next session with.
