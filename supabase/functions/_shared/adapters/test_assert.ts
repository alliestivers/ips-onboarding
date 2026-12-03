// Tiny local assertion helpers so adapter tests run offline (no remote std imports).

export class AssertionError extends Error {}

export function assert(cond: unknown, msg = 'assertion failed'): asserts cond {
  if (!cond) throw new AssertionError(msg);
}

export function assertEquals<T>(actual: T, expected: T, msg?: string): void {
  const a = JSON.stringify(actual);
  const e = JSON.stringify(expected);
  if (a !== e) throw new AssertionError(`${msg ? msg + ': ' : ''}expected ${e}, got ${a}`);
}

// deno-lint-ignore no-explicit-any
type ErrorClass<E extends Error> = new (...args: any[]) => E;

export function assertThrows<E extends Error>(fn: () => unknown, cls: ErrorClass<E>): E {
  try {
    fn();
  } catch (err) {
    if (err instanceof cls) return err;
    throw new AssertionError(`expected ${cls.name}, got ${(err as Error)?.name}`);
  }
  throw new AssertionError(`expected ${cls.name} to be thrown`);
}

export async function assertRejects<E extends Error>(
  fn: () => Promise<unknown>,
  cls: ErrorClass<E>,
): Promise<E> {
  try {
    await fn();
  } catch (err) {
    if (err instanceof cls) return err;
    throw new AssertionError(`expected ${cls.name}, got ${(err as Error)?.name}`);
  }
  throw new AssertionError(`expected ${cls.name} to be rejected`);
}
