// The names inside of the braces.
import { c, a, b } from './a';
import { b as z, b as y, a as x /* x */, } from './b';
import { type T, d, type S } from './c';
export { c, a, b, d };
export { x, y as w, z };
const { g, f: e, f } = require('./d');
module.exports = { e, d, c };
exports.b = 1;
exports.a = 2;
module.exports.c = 3;
export type { T, S };
declare function require(name: string): { [key: string]: number };
declare const module: { exports: { [key: string]: number } };
declare const exports: { [key: string]: number };
export { e, f, g };
