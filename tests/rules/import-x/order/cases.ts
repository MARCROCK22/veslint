// import-x/order: the modules of Node.js, the packages, and the files from the farthest to the closest.
import a from './sibling';
import fs from 'fs';
import b from '../parent';
import c from 'package';
import d from '.';
import './side-effect';
import type { E } from 'typed';
import f = require('path');
import g = fs.promises;
const h = require('./other');
const i = require('os');
// a comment
import j from '@scope/package'; // and another
import k from '/absolute';
export { a, b, c, d, f, g, h, i, j, k };
export type { E };
