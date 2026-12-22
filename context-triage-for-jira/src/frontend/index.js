import { invoke } from '@forge/bridge';
const el = document.getElementById('root');
el.textContent = 'Scoring this issue…';
invoke('getTriage').then((data) => {
  const checks = data.checks.map(c => `<li>${c.ok ? '✅' : '❌'} ${c.label}${c.ok ? '' : ' — ' + c.fix}</li>`).join('');
  el.innerHTML = `<h3>Context Triage — ${data.score}/100 · ${data.grade}</h3>
  <p>${data.issueKey}: ${data.summary}${data.demo ? ' (demo issue)' : ''}</p>
  <ul>${checks}</ul>
  <p><b>Next action:</b> ${data.nextAction}</p>
  <h4>Paste-ready triage comment</h4><pre>${data.commentDraft}</pre>`;
}).catch((e) => { el.textContent = 'Error: ' + String(e); });
