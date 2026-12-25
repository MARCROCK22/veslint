import { createRequire } from 'node:module';
import fs, { readFileSync, promises, default as named, readFileSync as sync } from 'node:fs';
import * as all from 'fs';
import { readFile } from 'node:fs/promises';
import type { readFileSync as OnlyType } from 'node:fs';
import { type readFileSync as onlyType } from 'node:fs';

declare const file: string;
const require = createRequire(import.meta.url);
const other = createRequire('/a.js');
const packagePath = './package.json';

const required = require('./a.json');
const parent = require('../a.json');
const percent = require('./a%20b.json');
const script = require('./a.js');
const bare = require('a.json');
const dynamic = require(file);
const from = other('./a.json');
let mutable = require('./a.json');
const typed: object = require('./a.json');
const cast = require('./a.json') as object;
const generic = require<object>('./a.json');
const { name } = require('./a.json');
const one = require('./a.json'), two = 2;
const commented = require(/* a */ './a.json');
const optional = require?.('./a.json');
export const exported = require('./a.json');

const read = JSON.parse(readFileSync(new URL('./a.json', import.meta.url), 'utf8'));
const buffer = JSON.parse(readFileSync(new URL('./a.json', import.meta.url)) as never);
const relative = JSON.parse(readFileSync('./a.json', 'utf8'));
const constant = JSON.parse(readFileSync(new URL(packagePath, import.meta.url), 'utf8'));
const absolute = JSON.parse(readFileSync(new URL('/a.json', import.meta.url), 'utf8'));
const escaped = JSON.parse(readFileSync(new URL('./a%20b.json', import.meta.url), 'utf8'));
const query = JSON.parse(readFileSync(new URL('./a?b.json', import.meta.url), 'utf8'));
const quote = JSON.parse(readFileSync(new URL("./it's.json", import.meta.url), 'utf8'));
const own = JSON.parse(readFileSync(new URL('./a.json', file), 'utf8'));
const text = JSON.parse(readFileSync(new URL('./a.txt', import.meta.url), 'utf8'));
const methods = [
  JSON.parse(fs.readFileSync('a.json', 'utf8')),
];
const viaDefault = JSON.parse(fs.readFileSync('a.json', 'utf8'));
const viaNamed = JSON.parse(named.readFileSync('a.json', 'utf8'));
const viaAll = JSON.parse(all.readFileSync('a.json', 'utf8'));
const viaSync = JSON.parse(sync('a.json', 'utf8'));
const viaComputed = JSON.parse(all['readFileSync']('a.json', 'utf8'));
const awaited = JSON.parse(await readFile('a.json', 'utf8'));
const awaitedPromises = JSON.parse(await promises.readFile('a.json', 'utf8'));
const awaitedAll = JSON.parse(await fs.promises.readFile('a.json', 'utf8'));
const awaitedSync = JSON.parse(await (readFileSync('a.json', 'utf8') as never));
const notAwaited = JSON.parse(readFile('a.json', 'utf8') as never);
const reviver = JSON.parse(readFileSync('a.json', 'utf8'), () => {});

const encodings = 1;
const nothing = JSON.parse(readFileSync('a.json', null) as never);
const missing = JSON.parse(readFileSync('a.json', undefined) as never);
const upper = JSON.parse(readFileSync('a.json', 'UTF-8' as never));
const object = JSON.parse(readFileSync('a.json', { encoding: 'utf8' }));
const quoted = JSON.parse(readFileSync('a.json', { 'encoding': 'utf8' }));
const flags = JSON.parse(readFileSync('a.json', { encoding: 'utf8', flag: 'r' }));
const latin = JSON.parse(readFileSync('a.json', 'latin1'));
const empty = JSON.parse(readFileSync('a.json', {}) as never);
const three = JSON.parse(readFileSync('a.json', 'utf8', 1 as never));

{
  const inner = require('./a.json');
}
export function load() {
  const inner = JSON.parse(readFileSync('a.json', 'utf8'));
  return [inner, required, parent, percent, script, bare, dynamic, from, mutable, typed, cast, generic, name, one, two];
}
export default [commented, optional, read, buffer, relative, constant, absolute, escaped, query, quote, own, text, methods];
export { viaDefault, viaNamed, viaAll, viaSync, viaComputed, awaited, awaitedPromises, awaitedAll, awaitedSync, notAwaited };
export { reviver, encodings, nothing, missing, upper, object, quoted, flags, latin, empty, three, OnlyType, onlyType };
