// import-x/first: imports before any other statement.
'use strict';
import { a } from './a';
const value = a;
import { b } from './b';
import type { C } from './c';
export { value };
import d = require('./d');
import { e } from './e';
type Uses = C | typeof b | typeof d | typeof e;
export type { Uses };
