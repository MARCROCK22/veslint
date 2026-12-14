// import-x/no-relative-parent-imports: nothing from a directory above.
import a from './a.js';
import b from '../b.js';
import c from '..';
import d from './nested/../../b.js';
import e from '../missing.js';
import f from 'fs';
import g = require('../b.js');
export * from '../b';
export { a, b, c, d, e, f, g };
