# Context Triage for Jira

Forge app for Codegeist 2026 (Apps for Software Teams). Adds an issue panel
that scores how actionable a Jira issue is (0–100) across seven weighted
checks — acceptance criteria, reproduction context, assignee, deliberate
priority, labels/components, freshness, overdue state — then lists each gap
with a concrete fix, names the single next action, and drafts a paste-ready
triage comment. Deterministic rules only: no LLM calls, no paid APIs, no data
leaves Atlassian, single `read:jira-work` scope.

## Develop / deploy (free Atlassian developer site required)
```bash
npm install
npm test
npm i -g @forge/cli
forge login
forge register        # writes the real app id into manifest.yml
forge deploy -e production
forge install         # choose your free Jira Cloud site
```
Then Developer Console → your app → Distribution → Sharing → enable sharing
for Jira → copy the installation link for judges. Do not add a license to the
manifest (licensed apps cannot use link sharing).

## Judge testing instructions
1. Open the installation link, install on any Jira Cloud site (admin required).
2. Open any issue → right sidebar → **Context Triage** panel.
3. Try a vague issue (no assignee, one-line description): expect a low score,
   a gap list, one next action, and a comment draft.
4. Add Given/When/Then acceptance criteria, steps to reproduce, an assignee,
   a non-Medium priority and a label; refresh: expect the score to rise to
   85–100 ("Ready to ship").
No configuration, API keys, or payment needed.
