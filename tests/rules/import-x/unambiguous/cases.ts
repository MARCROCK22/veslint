// import-x/unambiguous: a module has imports or exports.
const a = 1;
import('./b');
import c = require('./c');
namespace N { export const d = 1; }
