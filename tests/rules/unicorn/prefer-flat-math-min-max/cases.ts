export {};
declare const values: number[];
declare let a: number, b: number, c: number;

export const first = Math.min(a, Math.min(b, c));
export const second = Math.max(Math.max(a, b), c);
export const third = Math.min(Math.min(a, Math.min(b, c)), Math.min(1, 2), 3);
export const fourth = Math.min(Math.max(a, Math.max(b, c)), Math.min(1, 2));
export const fifth = Math.max(...values, Math.max(...values, 1));
export const sixth = Math.min((a, b), Math.min((b, c), (a)));
export const seventh = Math.min(/* ñ */ a, Math.min(b, c));
export const eighth = Math.min((/* ñ */ a), Math.min((b /* 😀 */), c));
export const ninth = Math.min(a, Math.min(b, c) /* 😀 */);
export const tenth = Math.min(
  a,
  Math.min(b, c),
);
export const eleventh = Math.min(Math.min());
export const twelfth = (Math).max(a, Math.max(b, c));
export const thirteenth = Math /* ñ */ . max(a, Math.max(b, c));
export const fourteenth = Math.max(a, (Math.max(b, c)));
export const fifteenth = Math.min(a, 1 + Math.min(b, Math.min(c, 'é😀'.length)));
export const sixteenth = Math.min<number>(a, Math.min(b, c));
export function* keywords() {
  if (a) return Math.min(a, Math.min(b, c))as number;
  yield(Math.min(a, Math.min(b, c)));
  yield[Math.min(a, Math.min(b, c))in values];
  for (const value of[Math.max(a, Math.max(b, c))]) a = value;
  return typeof Math.min(a, Math.min(b, c))in values;
}

// Not reported.
Math.min(a, b);
Math.min(a, Math.max(b, c));
Math.min(a, Math.min(b, c) as number);
Math.min(a, Math.min(b, c)!);
Math.min?.(a, Math.min(b, c));
Math?.min(a, Math.min(b, c));
Math.min(a, Math?.min(b, c));
Math['min'](a, Math['min'](b, c));
Math.min(a, ...[Math.min(b, c)]);
globalThis.Math.min(a, globalThis.Math.min(b, c));
Math.hypot(a, Math.hypot(b, c));
min(a, min(b, c));
declare function min(...numbers: number[]): number;
