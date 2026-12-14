// import-x/no-cycle with its options.
import { far } from './farther.mjs';
import './far.mjs';
import './back.mjs';
import './two.mjs';
import './lazy.mjs';
import type { lazy } from './lazy.mjs';
import 'fs';
export type { lazy as again } from './farther.mjs';
const later = import('./back.mjs');
const required = require('./far.mjs');
require(['./back.mjs', './two.mjs'], () => {});
define(['./lazy.mjs'], () => {});
console.log(far, later, required);
declare function define(names: string[], body: () => void): void;
export type { lazy };
