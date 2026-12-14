declare function require(name: string): any;
const a = require('./a');
const b = require('./b'), c = [require('./c')];
const d = 1;
function f() { const g = require('./g'); return g; }
const h = { i: require('./i') };
require('./j'); const k = 2;

const l = require('./l')

export { a, b, c, d, f, h, k, l };
