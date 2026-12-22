# Privacy Policy — Context Triage for Jira

Last updated: 2026-12-22

Context Triage for Jira ("the app") is an Atlassian Forge app for Jira Cloud
that scores how ready an issue is to work on and suggests the next triage
action.

## Data the app accesses

- The app requests a single Forge permission scope: `read:jira-work`
  (read-only access to Jira work items).
- When you open the Context Triage panel on an issue, the app reads that
  issue's fields (such as summary, description, assignee, priority, labels,
  and dates) through Atlassian's Forge platform APIs, solely to compute the
  readiness score and triage suggestion shown to you.

## Data the app stores or shares

- The app does **not** store personal data. It has no database and does not
  persist issue contents, user information, or usage data anywhere.
- The app does **not** send data to any third-party service, analytics
  provider, or external API. All scoring happens inside Atlassian's Forge
  runtime, and results are displayed only in your Jira issue panel.
- The app does not sell, rent, or share any data with anyone.

## Data retention and deletion

Because the app stores nothing, there is no retained data to delete.
Uninstalling the app from your Jira site removes it completely.

## Contact

Questions about this policy: yangrixu44@gmail.com
