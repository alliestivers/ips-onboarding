import { assert, assertEquals, assertRejects, assertThrows } from './test_assert.ts';
import { AdapterConfigError, adapterModes, getAdapter, MemoryOutbox, NotImplementedError } from './index.ts';

const envOf = (vars: Record<string, string>) => (name: string) => vars[name];
const noEnv = envOf({});

Deno.test('every adapter defaults to fake when no env is set', () => {
  assertEquals(adapterModes(noEnv), {
    iris: 'fake',
    sms: 'fake',
    email: 'fake',
    ai: 'fake',
    esign: 'fake',
    processors: 'fake',
  });
  for (const name of ['iris', 'sms', 'email', 'ai', 'esign', 'processors'] as const) {
    assertEquals(getAdapter(name, { env: noEnv }).mode, 'fake', name);
  }
});

Deno.test('MODE=real without credentials throws and names only the missing vars', () => {
  const err = assertThrows(
    () => getAdapter('sms', { env: envOf({ SMS_MODE: 'real', TWILIO_ACCOUNT_SID: 'AC_dummy_value' }) }),
    AdapterConfigError,
  );
  assert(err.message.includes('TWILIO_AUTH_TOKEN'));
  assert(err.message.includes('TWILIO_MESSAGING_SERVICE_SID'));
  assert(!err.message.includes('AC_dummy_value'), 'error must not echo env values');
});

Deno.test('MODE=real with credentials returns the real adapter (stubbed until its milestone)', async () => {
  const sms = getAdapter('sms', {
    env: envOf({
      SMS_MODE: 'real',
      TWILIO_ACCOUNT_SID: 'x',
      TWILIO_AUTH_TOKEN: 'x',
      TWILIO_MESSAGING_SERVICE_SID: 'x',
    }),
  });
  assertEquals(sms.mode, 'real');
  await assertRejects(async () => await sms.send('+12025550101', 'hi'), NotImplementedError);
});

Deno.test('an invalid mode value is rejected', () => {
  assertThrows(() => getAdapter('email', { env: envOf({ EMAIL_MODE: 'live' }) }), AdapterConfigError);
});

Deno.test('fake SMS records to the outbox and reports delivered', async () => {
  const outbox = new MemoryOutbox();
  const sms = getAdapter('sms', { env: noEnv, outbox });
  const res = await sms.send('+12025550101', 'Synthetic reminder', { thread: 't1' });
  assertEquals(res.status, 'delivered');
  assertEquals(outbox.byAdapter('sms').length, 1);
  assertEquals(outbox.entries[0].payload.providerMessageId, res.providerMessageId);
});

Deno.test('fake SMS parses a Twilio-shaped inbound post', async () => {
  const sms = getAdapter('sms', { env: noEnv });
  const body = new URLSearchParams({
    From: '+12025550101',
    To: '+12025550100',
    Body: 'yes',
    MessageSid: 'SM1',
  });
  const inbound = await sms.parseInbound(new Request('http://local/sms', { method: 'POST', body }));
  assertEquals(inbound, { from: '+12025550101', to: '+12025550100', body: 'yes', providerMessageId: 'SM1' });
});

Deno.test('fake email records the full message and returns thread-able ids', async () => {
  const outbox = new MemoryOutbox();
  const email = getAdapter('email', { env: noEnv, outbox });
  const res = await email.send({
    from: 'Ops at IPS <ops@mail.example.test>',
    to: ['owner01@example.test'],
    replyTo: 'reply+abc@mail.example.test',
    subject: 'Your application',
    text: 'Synthetic',
  });
  assert(res.rfcMessageId.startsWith('<fake-email-'));
  assertEquals(outbox.byAdapter('email')[0].payload.replyTo, 'reply+abc@mail.example.test');
});

Deno.test('fake IRIS starts with 30 synthetic leads and logs status changes', async () => {
  const outbox = new MemoryOutbox();
  const iris = getAdapter('iris', { env: noEnv, outbox });
  const lead = await iris.getLead('FAKE-IRIS-0001');
  assert(lead);
  assertEquals(await iris.getLead('FAKE-IRIS-0031'), null);
  await iris.updateLeadStatus('FAKE-IRIS-0001', 'submitted');
  assertEquals((await iris.getLead('FAKE-IRIS-0001'))?.status, 'submitted');
  assertEquals(outbox.byAdapter('iris')[0].operation, 'updateLeadStatus');
  const created = await iris.upsertLead({ externalId: 'new-1', dba: 'Synthetic New' });
  const again = await iris.upsertLead({ externalId: 'new-1', dba: 'Synthetic New Renamed' });
  assertEquals(created.leadId, again.leadId, 'upsert is idempotent by externalId');
  const rows = await iris.listMerchantsWithProcessing({ from: '2026-11-01', to: '2026-11-30' });
  assert(rows.length > 0 && rows.length < 30, 'some leads have no processing');
});

Deno.test('fake AI classifies by filename and flags internal stipulation comments', async () => {
  const ai = getAdapter('ai', { env: noEnv });
  const ok = await ai.classifyDocument({
    filename: 'bank_statement_oct.pdf',
    mime: 'application/pdf',
    expectedType: 'bank_statement',
  });
  assertEquals(ok.verdict, 'pass');
  const wrong = await ai.classifyDocument({
    filename: 'drivers_license.jpg',
    mime: 'image/jpeg',
    expectedType: 'bank_statement',
  });
  assertEquals(wrong.verdict, 'fail');
  const blurry = await ai.classifyDocument({
    filename: 'bank_statement_blurry.jpg',
    mime: 'image/jpeg',
    expectedType: 'bank_statement',
  });
  assertEquals(blurry.verdict, 'fail');

  const { items } = await ai.parseStipulation({
    text: '1. Copy of voided check\n2. Internal: rep to confirm MCC\n3. What is the average ticket?',
  });
  assertEquals(items.map((i) => i.kind), ['document', 'internal_comment', 'question']);
});

Deno.test('fake e-sign marks envelopes signed after the simulated delay', async () => {
  let t = Date.parse('2026-12-01T00:00:00Z');
  const esign = getAdapter('esign', { env: noEnv, now: () => new Date(t) });
  const { envelopeId } = await esign.createEnvelope('org/x/app.pdf', [{
    name: 'Test Owner',
    email: 'o@example.test',
  }]);
  assertEquals(await esign.getStatus(envelopeId), 'sent');
  t += 61_000;
  assertEquals(await esign.getStatus(envelopeId), 'signed');
});

Deno.test('fake processors produce never, stopped and healthy merchants deterministically', async () => {
  const processors = getAdapter('processors', { env: noEnv });
  const ids = Array.from({ length: 30 }, (_, i) => `merchant-${i}`);
  const a = await processors.listActivity(ids, { from: '2026-11-01', to: '2026-11-30' });
  const b = await processors.listActivity(ids, { from: '2026-11-01', to: '2026-11-30' });
  assertEquals(a, b);
  assert(a.some((r) => r.txnCount === 0) && a.some((r) => r.txnCount > 0));
});
