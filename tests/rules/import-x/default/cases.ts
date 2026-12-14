// import-x/default: a default import of a module without a default export.
import a from './lib/esm.mjs';
import b from './lib/nodefault.mjs';
import c, { named } from './lib/nodefault.mjs';
import d from './lib/as-default.mjs';
import e from './lib/from-default.mjs';
import f from './lib/from-missing.mjs';
import g from './lib/star.mjs';
import h from './lib/common.cjs';
import i from './lib/broken.mjs';
import j from './lib/missing.mjs';
import type k from './lib/nodefault.mjs';
import { default as l } from './lib/nodefault.mjs';
import * as m from './lib/nodefault.mjs';
import './lib/nodefault.mjs';
export { default as o } from './lib/nodefault.mjs';
export { a, b, c, d, e, f, g, h, i, j, l, m, named };
export type { k };
