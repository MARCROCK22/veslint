// import-x/no-restricted-paths: directories that do not import from others.
import a from '../server/a.js';
import b from '../shared/b.js';
import c from '../shared/allowed/c.js';
import d from './own.js';
import e from '../server/missing.js';
import f = require('../server/a.js');
export * from '../shared/b';
const g = import('../server/a');
export { a, b, c, d, e, f, g };
