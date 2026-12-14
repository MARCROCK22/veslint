// import-x/no-duplicates: one import of each module.
import { a } from './a';
import { b } from './b';
import { c } from './a';
import d from './b';
import * as e from './c';
import * as f from './c';
import { g } from './d';
import './d';
import type { H } from './a';
import type { I } from './a';
import { type J, k } from './e';
import { type L, m } from './e';
import type { N } from './f';
import { n, type O } from './f';
import { p } from './g'; // a comment
import { q } from './g';
import { r, } from './h';
import {
  s,
  /* t */ t,
  r as r,
} from './h';
import u from './i';
import u2 from './i';
import './j';
import { v } from './j';
import w from './k.json' with { type: 'json' };
import { x } from './k.json';
import { y } from './k.json' with { type: 'json' };
import type z from './l';
import type * as z2 from './l';
import type z3 from './l';
export { a, b, c, d, e, f, g, k, m, n, p, q, r, s, t, u, u2, v, w, x, y };
export type { H, I, J, L, N, O, z, z2, z3 };
declare module 'inner' {
  import { a } from './a';
  import { b } from './a';
  export { a, b };
}
