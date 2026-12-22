import React, { useEffect, useState } from 'react';
import ForgeReconciler, { Text, Heading, Stack, Badge, SectionMessage } from '@forge/react';
import { invoke } from '@forge/bridge';

const App = () => {
  const [data, setData] = useState(null);
  const [error, setError] = useState(null);
  useEffect(() => {
    invoke('getTriage').then(setData).catch((e) => setError(String(e)));
  }, []);
  if (error) return <SectionMessage title="Context Triage" appearance="error"><Text>{error}</Text></SectionMessage>;
  if (!data) return <Text>Scoring this issue…</Text>;
  return (
    <Stack space="space.150">
      <Heading as="h3">Context Triage — {data.score}/100 · {data.grade}</Heading>
      <Text>{data.issueKey}: {data.summary}{data.demo ? ' (demo issue)' : ''}</Text>
      {data.checks.map((c) => (
        <Text key={c.id}>
          <Badge appearance={c.ok ? 'added' : 'removed'}>{c.ok ? 'OK' : 'GAP'}</Badge>
          {' '}{c.label}{c.ok ? '' : ` — ${c.fix}`}
        </Text>
      ))}
      <SectionMessage title="Next action" appearance={data.risks.length ? 'warning' : 'success'}>
        <Text>{data.nextAction}</Text>
      </SectionMessage>
      <Heading as="h4">Paste-ready triage comment</Heading>
      <Text>{data.commentDraft}</Text>
    </Stack>
  );
};

ForgeReconciler.render(<App />);
