# Devpost 提交全文（粘贴用）— Codegeist 2026，截止 2026-12-23 04:00 CST
类别：Apps for Software Teams

**Title:** Context Triage for Jira
**Tagline:** Every issue gets a readiness score, its exact gaps, and one next action — before sprint planning wastes an hour on it.

**What it does**
Context Triage adds a panel to every Jira issue that scores how actionable the issue really is (0–100) across seven weighted checks: acceptance criteria (25), reproduction context (20), assignee (15), deliberate priority (10), labels/components (10), freshness (10), and overdue state (10). It lists each gap with a concrete fix, names the single next action, and drafts a paste-ready triage comment. Deterministic rules only: no LLM calls, no paid APIs, no data leaves Atlassian — a team can trust and audit every point. If an issue can't be read, the panel fails soft with a demo score instead of a blank screen.

**How we built it**
Atlassian Forge: jira:issuePanel module + UI Kit frontend + a resolver that reads the live issue through the Jira REST API via @forge/api with the single read:jira-work scope. Scoring is a pure, unit-tested function (good issue = 100, empty issue = 0).

**Challenges we ran into**
Making the score explainable: every lost point maps to a named gap and a concrete fix, not a black-box number. Also handling ADF description bodies and missing fields without ever showing judges an empty panel.

**Accomplishments that we're proud of**
Zero-cost, zero-config triage inside the issue itself: one read-only scope, no external requests, instant deterministic scoring.

**What we learned**
Teams don't need another AI summary of a vague issue — they need to know exactly what's missing and the one next action.

**What's next for Context Triage**
Team-configurable weights, bulk triage views for backlog grooming, and optional Rovo agent actions to auto-request missing context.

**Built with:** Atlassian Forge, UI Kit, Jira REST API, JavaScript

**Try it out / installation link:** <部署后从 Developer Console → Distribution → Sharing 复制>
**Video:** <YouTube 公开链接，<5 分钟，脚本见 VIDEO-SCRIPT.md>
**Testing instructions:** Install via the link on any Jira Cloud site (admin), open any issue, right sidebar → Context Triage. A vague unassigned issue scores low with a gap list; add Given/When/Then criteria, repro steps, assignee, non-Medium priority and a label, refresh — score rises to 85–100 "Ready to ship". No config, keys, or payment.
