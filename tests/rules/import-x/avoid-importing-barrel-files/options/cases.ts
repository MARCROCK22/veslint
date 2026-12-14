// import-x/avoid-importing-barrel-files with its options.
import { v1 } from '../lib/barrel.mjs';
import { v2 } from '../lib/few.mjs';
import { a } from '../lib/small.mjs';
import object from '../lib/object.mjs';
console.log(v1, v2, a, object);
