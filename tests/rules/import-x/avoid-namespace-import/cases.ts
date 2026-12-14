// import-x/avoid-namespace-import: no namespace imports but of types.
import * as a from './a';
import type * as b from './b';
import c, * as d from './d';
import { e } from './e';
import f = require('./f');
export * as g from './g';
export { a, b, c, d, e, f };
