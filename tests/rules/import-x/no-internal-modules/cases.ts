// import-x/no-internal-modules: no modules from inside of another one.
import a from './files';
import b from './files/a';
import c from './files/deep/b';
import d from 'package/deep/file';
import e from '@scope/package';
import f from '@scope/package/deep';
import g from '../no-internal-modules/cases';
import h from '../../no-unresolved/files/a';
import i = require('./files/deep/b');
export * from './files/deep/b.js';
export { type J } from './missing/deep';
import k from 'fs/promises';
const l = require('./files/deep/b');
export { a, b, c, d, e, f, g, h, i, k, l };
