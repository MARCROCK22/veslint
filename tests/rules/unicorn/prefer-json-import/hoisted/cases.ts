import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const data = require('./it\'s "a".json');
console.log(data);
