export const groups = {
  method() { return 1; },
  long() {
    return 2;
  },
  b10: 1,
  b9: null,
  key: 1,
  id: 2,
};
export const { long, id, key, other = null } = groups as any;
