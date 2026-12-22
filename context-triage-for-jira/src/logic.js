// Context Triage — pure, testable logic (no network, no paid APIs).
export function textOf(adf) {
  if (!adf) return '';
  if (typeof adf === 'string') return adf;
  let out = '';
  const walk = (n) => {
    if (!n || typeof n !== 'object') return;
    if (n.type === 'text' && n.text) out += n.text + ' ';
    (n.content || []).forEach(walk);
  };
  walk(adf);
  return out.trim();
}

export function triage(issue, now = Date.now()) {
  const f = (issue && issue.fields) || {};
  const summary = f.summary || '';
  const desc = textOf(f.description);
  const body = (summary + ' ' + desc).toLowerCase();
  const checks = [];
  const add = (id, label, ok, weight, fix) => checks.push({ id, label, ok: !!ok, weight, fix });

  add('acceptance', 'Acceptance criteria present',
    /acceptance criteria|given .+ when .+ then|definition of done|expected (behaviour|behavior|result)/.test(body),
    25, 'Add Given/When/Then acceptance criteria so "done" is testable.');
  add('repro', 'Reproduction / context present',
    /steps to reproduce|repro|expected|actual|environment|version|log|error/.test(body) || desc.length > 280,
    20, 'Add context: steps, expected vs actual, environment/version, logs.');
  add('assignee', 'Has an assignee', !!f.assignee, 15, 'Assign an owner — unassigned work silently stalls.');
  add('priority', 'Priority set', !!(f.priority && f.priority.name && f.priority.name !== 'Medium') || /urgent|blocker|critical/.test(body),
    10, 'Set a deliberate priority (default Medium hides real urgency).');
  add('labels', 'Labels / component set', (f.labels && f.labels.length > 0) || (f.components && f.components.length > 0),
    10, 'Add a label or component so the issue is findable in reports.');
  const updated = f.updated ? Date.parse(f.updated) : NaN;
  const staleDays = Number.isFinite(updated) ? Math.floor((now - updated) / 86400000) : null;
  add('fresh', 'Touched in the last 14 days', staleDays !== null && staleDays <= 14, 10,
    staleDays === null ? 'No update timestamp available.' : `Stale for ${staleDays} days — confirm it is still valid or close it.`);
  const due = f.duedate ? Date.parse(f.duedate) : NaN;
  const overdue = Number.isFinite(due) && due < now && !/done|closed|resolved/i.test((f.status && f.status.name) || '');
  add('due', 'Not overdue', !overdue, 10, 'Past its due date — renegotiate the date or escalate.');

  const score = checks.reduce((s, c) => s + (c.ok ? c.weight : 0), 0);
  const grade = score >= 85 ? 'Ready to ship' : score >= 60 ? 'Workable, with gaps' : score >= 35 ? 'Needs triage' : 'Not actionable yet';
  const risks = checks.filter(c => !c.ok).map(c => ({ label: c.label, fix: c.fix }));
  const nextAction = risks.length
    ? risks[0].fix
    : 'No gaps found. Pull it into the sprint and start.';
  const commentDraft = [
    `Context Triage: ${score}/100 — ${grade}.`,
    risks.length ? 'Gaps to close:' : 'No gaps found.',
    ...risks.map(r => `- ${r.label}: ${r.fix}`),
    `Next action: ${nextAction}`,
  ].join('\n');
  return { score, grade, checks, risks, staleDays, overdue, nextAction, commentDraft };
}

