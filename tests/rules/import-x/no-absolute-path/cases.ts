// import-x/no-absolute-path: no modules from the root of the file system.
import a from '/absolute/a';
import b from './relative';
export * from '/absolute/b';
import c = require('/absolute/c');
const d = require('/absolute/d');
const e = import('/absolute/e');
import type { F } from "/absolute/f";
import '/';
export { a, b, c, d, e };
export type { F };
