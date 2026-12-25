// unicorn/text-encoding-identifier-case (81.0.2): the fix is for the `readFile` of `node:fs` only.
/* global require */
import * as filesystem from 'node:fs';
import { promises, readFile } from 'fs';
import * as storage from 'custom-storage';
declare const file: string;
const own = { readFile(_file: string, key: string) { return key; } };
const required = require('node:fs/promises');
filesystem.readFileSync(file, 'UTF-8');
filesystem.promises.readFile(file, 'UTF-8');
promises.readFile(file, 'UTF-8');
readFile(file, 'UTF-8', () => {});
storage.promises.readFile(file, 'UTF-8');
own.readFile(file, 'UTF-8');
required.readFile(file, 'UTF-8');
require('fs').readFileSync(file, 'UTF-8');
require.resolve('utf-8' as string);
export function load(fs: typeof storage) { return fs.readFile(file, 'UTF-8'); }
