// GET /functions/v1/health → which adapters are fake/real and the comms mode. No secrets, no PII.
import { adapterModes } from '../_shared/adapters/index.ts';

Deno.serve(() => {
  let adapters: Record<string, string>;
  try {
    adapters = adapterModes();
  } catch (err) {
    return Response.json({ ok: false, error: (err as Error).message }, { status: 500 });
  }
  const commsMode = Deno.env.get('COMMS_MODE') ?? 'log';
  return Response.json({ ok: true, adapters, comms_mode: commsMode });
});
