// import-x/newline-after-import: an empty line after the imports.
import { a } from './a';
import { b } from './b';
const c = a;
import d = require('./d');
export { b, c, d };

import { e } from './e'; // a comment of its line
export const f = e;

import { g } from './g'
;[1].map(g);
namespace N {
  import h = c.h;
  export const i = h;
}
import {
  j,
} from './j';
@j
export class K {}
export { N };
