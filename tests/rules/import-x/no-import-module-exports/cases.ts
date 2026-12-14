// import-x/no-import-module-exports: no `module.exports` next to imports.
import a from './a';
import { b } from './b';
module.exports = a;
exports.b = b;
module.exports.c = 1;
const d = module.exports;
module['exports'] = d;
function local(exports: { e: number }, module: { exports: number }) {
  exports.e = 1;
  module.exports = 2;
}
local({ e: 1 }, { exports: 1 });
