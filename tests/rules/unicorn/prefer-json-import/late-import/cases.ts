import { createRequire } from 'module';
const require = createRequire(import.meta.url);
const data = require('./a.json');
const again = require('./b.json');
console.log(data, again);
export * from './side-effect.js';
