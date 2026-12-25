export const values = {
  a: 'z',
  b: 'y',
  d: () => 1,
  c: 'y',
  e() {},
};
export const { a = 3, b = 2, c, d = () => 1 } = values as any;
