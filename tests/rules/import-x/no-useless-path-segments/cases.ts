// import-x/no-useless-path-segments: the shortest path to a module.
import a from './files/../files/a';
import b from './/files/a';
import c from '../no-useless-path-segments/files/a';
import d from './files/';
import e from './files/index';
import f from './files/index.js';
import g from './missing/../files/a';
import h from '.';
import i from './';
import j from 'fs/../path';
import k from './files/a';
export * from "./files//a";
import('./files/./a');
export { a, b, c, d, e, f, g, h, i, j, k };
