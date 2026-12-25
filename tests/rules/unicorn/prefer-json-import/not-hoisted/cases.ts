import { createRequire } from 'module';
import './side-effect.js';
const require = createRequire(import.meta.url);
const data = require('./a.json');
console.log(data);
