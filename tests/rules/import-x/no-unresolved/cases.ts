// import-x/no-unresolved: the modules of imports and exports that no resolver finds.
import a from './files/a';
import b from './files/missing';
import c from './files/B.js';
import fs from 'node:fs';
import path from 'path';
import type { D } from './files/missing-types';
import { type E } from './files/missing-types';
import e = require('./files/missing-equals');
export * from './files/b.json';
export * from './files/missing-all';
export { f } from './files';
export { g } from './files/empty';
import '@scope/missing/deep';
const h = require('./files/missing');
const i = import('./files/missing-dynamic');
const j = import(`./files/${a}`);
export { a, b, c, fs, path, e, h, i, j };
export type { D, E };
