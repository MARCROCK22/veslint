// import-x/named with `commonjs`.
const { value, missing } = require('../lib/esm.mjs');
const { missing: renamed, ['computed']: computed, ...rest } = require('../lib/esm.mjs');
let { a: { b } } = require('../lib/esm.mjs');
const { 'missing': text } = require('../lib/esm.mjs');
const all = require('../lib/esm.mjs');
const { missing: two } = require('../lib/esm.mjs', 1);
const { missing: other } = load('../lib/esm.mjs');
const { a } = require('../lib/broken.mjs');
const { nothing } = require('../lib/absent.mjs');
var { } = require('../lib/esm.mjs');
console.log(value, missing, renamed, computed, rest, b, text, all, two, other, a, nothing);
