// unicorn/prefer-export-from (81.0.2): the modules keep the order in which they are evaluated, and
// an `export … from` is joined only when its attributes are the same.
import { value } from 'first';
import 'second';
import { third } from 'third';
import value4, * as namespace4 from 'fourth';
import * as path from './last' with { type: 'json' };
export { value };
export { third };
export { other } from 'third';
export { namespace4, path };
export const snapshot = value4;
