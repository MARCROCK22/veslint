// With "absolute-first", the modules of packages go before relative ones.
import { a } from './a';
import { b } from 'b';
import c = require('c');
import D = c.D;
import { e } from '../e';
import f = require('./f');
export { a, b, c, D, e, f };
