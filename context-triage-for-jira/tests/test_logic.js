import assert from 'node:assert';
import { triage, textOf } from '../src/logic.js';
const now = Date.parse('2026-12-16T00:00:00Z');

const good = { fields: {
  summary: 'Fix login',
  description: { type: 'doc', content: [{ type: 'paragraph', content: [{ type: 'text',
    text: 'Steps to reproduce: open Safari. Expected: login. Actual: nothing. Acceptance criteria: Given a user, when they tap login, then they reach home.' }] }] },
  assignee: { displayName: 'A' }, priority: { name: 'High' }, labels: ['auth'],
  updated: '2026-12-15T00:00:00Z', duedate: '2026-12-20', status: { name: 'In Progress' },
} };
const g = triage(good, now);
assert.strictEqual(g.score, 100, JSON.stringify(g));
assert.strictEqual(g.risks.length, 0);

const bad = { fields: { summary: 'Broken', description: 'it fails', assignee: null,
  priority: { name: 'Medium' }, labels: [], updated: '2026-11-01T00:00:00Z',
  duedate: '2026-12-01', status: { name: 'To Do' } } };
const b = triage(bad, now);
assert.ok(b.score < 35, 'bad score ' + b.score);
assert.strictEqual(b.overdue, true);
assert.ok(b.commentDraft.includes('Context Triage'));
assert.strictEqual(textOf('plain'), 'plain');
assert.strictEqual(textOf(null), '');
console.log('ALL TESTS PASS', { good: g.score, bad: b.score, grade: b.grade });
