// import-x/consistent-type-specifier-style: where the `type` of an import goes.
import type { A } from './a';
import { type B } from './b';
import { c, type D } from './c';
import e, { type F, type G as H } from './e';
import i, { j, type K, l } from './i';
import type * as N from './n';
import type O from './o';
import { type default as P } from './p';
import type {
  Q,
  R as S,
} from './q';
import { type T, } from './t'; import { /* kept */ type U } from './u';
import {
  v, // a comment
  type W,
  type 'x-y' as X,
} from './v';
import type { A2 } from './b';
import {} from './y';
import type {} from './z';
export type { A, B, D, F, H, K, M, N, O, P, Q, S, T, U, W, X, A2 };
export { c, e, i, j, l, v };
