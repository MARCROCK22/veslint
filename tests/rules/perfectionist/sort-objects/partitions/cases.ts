declare const key: string;
export const parts = {
  c: 1,
  b: 2,

  a: 3,
  // part
  B: 4,
  A: 5,
  [key]: 6,
  d: 7,
  C: 8,
};
export const { [key]: z, y, x } = parts as any;
