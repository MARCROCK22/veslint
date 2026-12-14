// import-x/no-nodejs-modules: no modules of Node.js.
import a from 'fs';
import b from 'node:fs';
import c from 'fs/promises';
import d from './fs';
import e from 'lodash';
import f = require('path');
export * from 'node:test';
const g = require('child_process');
const h = import('os');
import type { I } from 'stream';
import j from 'test';
export { a, b, c, d, e, f, g, h, j };
export type { I };
