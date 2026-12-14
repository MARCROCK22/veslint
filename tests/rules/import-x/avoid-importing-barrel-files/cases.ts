// import-x/avoid-importing-barrel-files: imports of a module that only passes others on.
import { v1 } from './lib/barrel.mjs';
import { v2 } from './lib/few.mjs';
import { a } from './lib/small.mjs';
import object from './lib/object.mjs';
import { b } from './lib/declares.mjs';
import type { v3 } from './lib/barrel.mjs';
import { type v4 } from './lib/barrel.mjs';
import './lib/barrel.mjs';
export * from './lib/barrel.mjs';
export type * from './lib/barrel.mjs';
export { v2 as again } from './lib/barrel.mjs';
export { type v2 as erased } from './lib/barrel.mjs';
import equals = require('./lib/barrel.mjs');
import type erased2 = require('./lib/barrel.mjs');
const required = require('./lib/barrel.mjs');
const lazy = import('./lib/barrel.mjs');
console.log(v1, v2, a, object, b, equals, required, lazy);
export type { v3, v4, erased2 };
