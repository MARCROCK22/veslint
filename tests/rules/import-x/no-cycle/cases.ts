// import-x/no-cycle: modules from which there is a way back to this one.
import { two } from './lib/two.mjs';
import { one } from './lib/one.mjs';
import './lib/three.mjs';
import './lib/free.mjs';
import './lib/pending.mjs';
import './lib/only-here.mjs';
import './lib/broken.mjs';
import './lib/absent.mjs';
import './cases.ts';
import type { later } from './lib/dynamic.mjs';
import { type later as l2 } from './lib/dynamic.mjs';
export * from './lib/through-dynamic.mjs';
export { later as l3 } from './lib/dynamic.mjs';
const lazy = import('./lib/dynamic.mjs');
const required = require('./lib/common.cjs');
console.log(two, one, lazy, required);
export type { later, l2 };
