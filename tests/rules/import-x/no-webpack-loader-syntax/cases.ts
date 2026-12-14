// import-x/no-webpack-loader-syntax: no loaders in the name of a module.
import './a';
import 'style!css!./b';
import c = require('my-loader!./c');
declare function require(name: string): any;
require('babel!lodash');
require('babel!lodash', 1);
export { d } from '-!./d';
export * from '!e';
import('./f!');
import(`./g!`);
export { c };
