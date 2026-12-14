// import-x/no-commonjs: modules are imported and exported with their syntax.
declare const module: any, exports: any;
declare function require(name: string): any;
const a = require('a');
const b = a || require('b');
if (a) { require('c'); }
function f() { return require(`d`); }
require(a);
module.exports = { a, b, f };
module.exports = a;
exports.a = 1;
module?.exports;
{ const exports = { a: 1 }; exports.a; { exports.a; } }
try { require('e'); } catch {}
new (require('f'))();
export {};
