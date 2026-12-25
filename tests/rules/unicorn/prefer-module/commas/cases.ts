// unicorn/prefer-module (81.0.2): a trailing comma in the call of `require`.
/* global require, module */
const file = require('file',);
const { data } = require('./data.json',);
require('side-effect',);
export { file, data };
