// import-x/no-unassigned-import: an import is for its names.
import './a';
import {} from './b';
import 'c';
import { d } from './d';
import e = require('./e');
declare function require(name: string): any;
require('f');
const g = require('g');
require(`h`);
export { d, e, g };
