declare function use(...args: unknown[]): number;

const c = 1, a = 2, B = 3;
let z, y = 1, x: string;
var { r, q } = { r: 1, q: 2 }, p = 3, [o] = [1];

const second = 1, first = second;
const useIt = first2(), first2 = () => 1;
const later = () => earlier, earlier = 1;
const called = (() => inner)(), inner = 1;
const e1 = d1, d1 = 2;
const { k = j0 } = { k: 1 }, j0 = 5;
const computed = { [keyName]: 1 }, keyName = 'k';
const callback = [1].map(() => base), base = 2;
const tpl = `${sub}`, sub = 's';

for (let j = 0, i = 1; i < j; i++) use(i);
for (const one of [1]) use(one);

const /* c */ cc = 1, // after cc
  /* b */ bb = 2,
  // eslint-disable-next-line perfectionist/sort-variable-declarations
  aa = 3,
  ab = 4;
declare const zz: number, yy: string;
export const n = 1, m = 2;
