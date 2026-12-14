import { a } from './a';
// a comment
export const b = a;
import { c } from './c';

/* another */
export { c };
declare function require(name: string): any;
const d = require('./d');
// one more

export { d };
