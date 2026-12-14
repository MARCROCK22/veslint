// import-x/no-namespace: the names of a module are imported one by one.
import * as a from './a';
import * as b from './b';
import * as c from './c';
import type * as d from './d';
import e, * as f from './f';
import * as g from './g';
import * as h from './h';
import * as i from './i';
import * as j from './j';
const one = 1;
a.one(a.two, a['three'], (a.four));
b[one];
export { c };
export type D = d.D;
f.default();
(() => { const two = 2; g.two(two); g.one; })();
function scoped(this: unknown, deep: number) { return () => h.deep(deep, h.Array, h.Map, Map); }
i.x = 1;
j?.y;
export const used = [e, scoped, typeof a.one];
