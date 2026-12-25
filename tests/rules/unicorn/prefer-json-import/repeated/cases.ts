import { createRequire } from 'module';
const require = createRequire(import.meta.url), other = 1;
const data = require('./a.json');
console.log(data, other);
