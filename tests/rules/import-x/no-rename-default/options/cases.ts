// import-x/no-rename-default with its options.
import account from '../lib/bound.mjs';
import second from '../lib/assigned.mjs';
import Person from '../lib/klass.mjs';
import findUser from '../lib/fn.mjs';
const required = require('../lib/fn.mjs');
const getUser = require('../lib/fn.mjs');
const { default: renamed } = require('../lib/fn.mjs');
const { default: getUser2 = 1 } = require('../lib/fn.mjs');
const { other, ...rest } = require('../lib/fn.mjs');
const Klass = require('../lib/klass.mjs'), two = require('../lib/fn.mjs');
const broken = require('../lib/broken.mjs');
let late;
late = require('../lib/fn.mjs');
console.log(account, second, Person, findUser, required, getUser, renamed, getUser2, other, rest, Klass, two, broken, late);
