// The imports without names at the top.
import a from './a';
import './b';
const code = a;
import fs from 'fs';
import './c';
export { code, fs };
