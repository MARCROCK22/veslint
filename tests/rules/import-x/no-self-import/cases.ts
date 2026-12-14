// import-x/no-self-import: a module does not import itself.
import a from './cases.ts';
import b from './cases';
import c from '../no-self-import/cases.ts';
import d = require('./cases.ts');
const e = require('./cases.ts');
const f = import('./cases.ts');
export * from './cases.ts';
import g from '.';
export { a, b, c, d, e, f, g };
