// require, require([…]) and define([…]), and what `ignore` names.
const a = require('../files/a');
const b = require('../files/missing');
const c = require('ignored/module');
const d = require('missing', 1);
const e = require(b);
require(['../files/a', '../files/missing', 'require'], () => {});
define(['exports', './missing'], () => {});
declare function require(...given: unknown[]): unknown;
declare function define(...given: unknown[]): unknown;
export { a, c, d, e };
