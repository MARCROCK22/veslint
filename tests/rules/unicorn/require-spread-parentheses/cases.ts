declare const a: string[];
declare const b: string[] | undefined;
declare const flag: boolean;
declare const record: { x: number } | undefined;
declare function fn(...all: unknown[]): unknown;
declare function load(): Promise<string[]>;

// Every type of the list.
export const logical = [...b ?? a];
export const conditional = [...flag ? a : b!];
export const binary = [...'ñ 😀' + 'b'];
export const cast = [...a as string[]];
export const satisfied = [...a satisfies string[]];
export const asserted = [...<string[]>a];
export const nested = [...flag ? [...b || a] : a];
export const object = { ...record && record, ...flag ? { y: 1 } : {}, ...record ?? {} };
fn(...flag ? a : a, ...b ?? a);
new Set(...[a] || []);
let kept = a;
fn(...kept = a);
fn(...kept ??= a);
export async function wait() {
  return [...await load(), ...(await load())];
}
export function* steps(): Generator<string[], void, string[]> {
  fn(...yield a);
  fn(...yield* [a] as never);
}

// Not one of them, or in parentheses.
fn(...a, ...(b ?? a), ...((flag ? a : a)), ...b!, ...a.map((x) => x || x), ...[a || b], ...new Set(a));
fn(...typeof flag, ...!flag as never, ...(a) as string[]);
export const [first, ...rest] = a;
export const { x, ...others } = record!;

// Comments: they go inside the parentheses.
fn(.../* one */ b ?? /* two */ a /* three */);
fn(
  ...
  // one
  // two
  b ?? a,
);
fn(.../** @type {string[]} */ a as string[]);
fn(
  // before
  ...b ?? a,
);
// No fix.
fn(...
  // @ts-expect-error reason
  1 + 2);
fn(...
  /* one */
  /* @ts-ignore */
  1 + 2);
fn(...
  // x@ts-ignored
  b ?? a);
fn(
  // @ts-expect-error reason
  ...1 + 2);
fn(...(a) || (b));
fn(... b ?? a);
fn(...b
  ?? a);
