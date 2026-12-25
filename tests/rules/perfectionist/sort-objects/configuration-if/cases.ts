declare function skip(value: unknown): any;
declare function deep(value: unknown): any;
declare const lib: { skip: typeof skip };
skip({ b: 1, a: 2 });
lib.skip({ b: 1, a: 2 });
deep({ b: 1, a: 2222, c: { d: 1, eeee: 2 } });
export const descending = { a: 1, b: 2, c: { d: 1, e: 2 } };
// unsorted
const first = { b: 1, a: 2 };
// unsorted
export const second = { b: 1, a: 2 };
/* unsorted */
skip({ x: { b: 1, a: 2 } });
export const property = {
  // unsorted
  z: { b: 1, a: 2 },
  descending: { a: 1, b: 2 },
};
export const numbers = { 10: 'a', 9: 'b' };
export const { b, a, c } = first as any;
export const { d, e, ...others } = first as any;
export const list = [{ b: 1, a: 2 }];
export const last = { b: 1, a: 2 };
