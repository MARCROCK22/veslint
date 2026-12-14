// import-x/no-relative-packages: another package is imported by its name.
import a from './own.js';
import b from '../two/index.js';
import c from '../two';
import d from '../two/lib/deep.js';
import e from '../three/index.js';
import f from '../two/missing.js';
import g = require('../two/index.js');
export * from '../two/lib/deep';
export { a, b, c, d, e, f, g };
