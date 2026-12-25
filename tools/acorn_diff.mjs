// Dev-time: compares acorn/ (tools/acorn_dump.v) with what it is a port of, the parser of the Svelte
// compiler (src/compiler/phases/1-parse/acorn.js: acorn, and @sveltejs/acorn-typescript for
// lang="ts"): the tree, the comments, and the message and the place of the errors.
//   V=<path to v> node tools/acorn_diff.mjs <folder with node_modules> [folder or file]...
// (ACORN_DUMP: tools/acorn_dump.v already built; SHOW: how many kinds of differences to print; PIN: a file
// for the cases acorn/acorn_test.v checks, tests/acorn_cases.json.)
// The texts are the .js, .mjs, .ts, .mts and .cts files of the folders, the texts of the calls to
// `test`, `testFail` and `testFailAssert` of acorn's own tests (a folder with driver.js), and the lines
// `name|code` of a .txt file. Each is read as a program, and the short ones as an expression, a pattern, a type…,
// with and without TypeScript.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import vm from 'node:vm';
import { execFileSync, spawnSync } from 'node:child_process';
import { pathToFileURL } from 'node:url';

const root = path.resolve(import.meta.dirname, '..');
const [modules, ...sources] = process.argv.slice(2);
const compiler = name => import(pathToFileURL(path.resolve(modules, 'node_modules/svelte/src/compiler', name)));
const svelte = await compiler('phases/1-parse/acorn.js');
const state = await compiler('state.js');
state.reset({ filename: undefined });

const texts = new Set();
const isTest = dir => fs.existsSync(path.join(dir, 'driver.js'));
const ownTests = dir => {
  const add = text => { if (typeof text === 'string') texts.add(text); };
  const context = vm.createContext({ console, exports: {}, process, setTimeout });
  context.require = name => name.endsWith('driver.js')
    ? { test: add, testFail: add, testAssert: add, misMatch: () => null }
    : new Proxy({}, { get: () => new Proxy(function () {}, { get: () => () => {}, apply: () => ({}) }) });
  for (const file of fs.readdirSync(dir)) {
    if (!/^tests.*\.js$/.test(file)) continue;
    try { vm.runInContext(`(function () {${fs.readFileSync(path.join(dir, file), 'utf8')}\n})()`, context); }
    catch (error) { console.log(`${file}: ${error.message}`); }
  }
};
const walk = dir => {
  if (isTest(dir)) return ownTests(dir);
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(file);
    else if (/\.(js|mjs|ts|mts|cts)$/.test(entry.name) && fs.statSync(file).size < 40_000) texts.add(fs.readFileSync(file, 'utf8'));
  }
};
for (const source of sources) {
  if (source.endsWith('.txt')) {
    for (const line of fs.readFileSync(source, 'utf8').split('\n')) if (line.includes('|')) texts.add(line.slice(line.indexOf('|') + 1));
  } else walk(source);
}

const cases = [];
for (const text of texts) {
  if (!text.isWellFormed() || text.startsWith('\ufeff')) continue;
  for (const ts of [false, true]) {
    cases.push(['program', ts, text]);
    if (text.length > 400) continue;
    cases.push(['expression', ts, text], ['each', ts, text], ['pattern', ts, text], ['statement', ts, text], ['parameters', ts, `(${text})`]);
    if (ts) cases.push(['annotation', ts, `: ${text}`], ['type_parameters', ts, `<${text}>`]);
  }
}

const quoted = text => {
  let out = '"';
  for (const c of text) {
    const code = c.codePointAt(0);
    // Half a surrogate pair is the three bytes it would be alone.
    const bytes = code >= 0xd800 && code <= 0xdfff ? [0xe0 | code >> 12, 0x80 | code >> 6 & 63, 0x80 | code & 63] : Buffer.from(c);
    for (const b of bytes) out += b < 0x20 || b >= 0x7f || b === 0x22 || b === 0x5c ? `\\x${b.toString(16).padStart(2, '0')}` : String.fromCharCode(b);
  }
  return out + '"';
};
const bits = value => {
  const view = new DataView(new ArrayBuffer(8));
  view.setFloat64(0, value);
  return view.getBigUint64(0).toString(16).padStart(16, '0');
};
const skipped = new Set(['type', 'start', 'end', 'loc', 'range', 'sourceFile', 'leadingComments', 'trailingComments', 'extra']);
// What the port leaves out: the values these have when the source says nothing.
const unsaid = (type, key, value) => (type === 'Program' && key === 'sourceType') || (key === 'attributes' && value.length === 0)
  || (/^(Im|Ex)portSpecifier$/.test(type) && /^(im|ex)portKind$/.test(key) && value === 'value');

const tree = (value, at) => {
  if (value === null || value === undefined) return '_';
  if (Array.isArray(value)) return `[${Array.from(value, item => tree(item, at)).join(' ')}]`;
  if (typeof value === 'string') return quoted(value);
  if (typeof value === 'number') return `#${bits(value)}`;
  if (typeof value === 'boolean') return 'true';
  if (typeof value !== 'object' || typeof value.type !== 'string') return `?${typeof value}`;
  const props = { ...value };
  if (props.regex) { props.regex = `${props.regex.pattern}/${props.regex.flags}`; delete props.value; }
  if (typeof props.bigint === 'string') delete props.value;
  if (value.type === 'TemplateElement') { Object.assign(props, value.value); delete props.value; }
  const given = Object.keys(props).filter(key => !skipped.has(key) && props[key] !== undefined && props[key] !== null && props[key] !== false && !unsaid(value.type, key, props[key]));
  const own = [...given.filter(key => typeof props[key] !== 'object').sort(), ...given.filter(key => typeof props[key] === 'object')];
  return `(${value.type} ${at(value.start)} ${at(value.end)}${own.map(key => ` ${key}=${tree(props[key], at)}`).join('')})`;
};

const functions = {
  expression: svelte.parse_expression_at, each: svelte.parse_each_expression_at, statement: svelte.parse_statement_at,
  pattern: svelte.parse_pattern_at, annotation: svelte.parse_type_annotation_at,
  type_parameters: svelte.parse_type_parameters_at, parameters: svelte.parse_parameters_at,
};
const expected = ([kind, ts, text]) => {
  const offsets = /^[\x00-\x7f]*$/.test(text) ? null : [];
  if (offsets) {
    let byte = 0;
    for (const c of text) {
      offsets.push(byte);
      if (c.length === 2) offsets.push(byte);
      byte += Buffer.byteLength(c);
    }
    offsets.push(byte);
  }
  const at = index => offsets ? offsets[index] ?? `+${index - text.length}` : index;
  const comments = [];
  state.set_source(text);
  try {
    const node = kind === 'program' ? svelte.parse(text, comments, ts, true) : functions[kind]({ template: text, ts, root: { comments } }, 0);
    const all = comments.map(c => ` ${c.type} ${at(c.start)} ${at(c.end)} ${quoted(kind === 'program' || !/\n/.test(c.value) ? text.slice(c.start + 2, c.type === 'Block' ? c.end - 2 : c.end) : text.slice(c.start + 2, c.end - 2))}`);
    return tree(node, at) + all.join('');
  } catch (error) {
    if (!error.code) return `error none ${quoted(error.message)}`;
    const place = error.position?.[0];
    const message = error.code === 'unexpected_eof' ? '' : error.message.replace(/\nhttps:\/\/svelte\.dev\/e\/\w+$/, '');
    return `error ${typeof place === 'number' ? at(place) : 'none'} ${error.code === 'unexpected_eof' ? 'eof' : quoted(message)}`;
  }
};

const out = fs.mkdtempSync(path.join(os.tmpdir(), 'acorn-'));
const bin = process.env.ACORN_DUMP ?? path.join(out, 'acorn_dump');
if (!process.env.ACORN_DUMP) execFileSync(process.env.V ?? 'v', [...(process.env.VFLAGS_DUMP ?? '').split(' ').filter(Boolean), '-o', bin, path.join(root, 'tools/acorn_dump.v')], { cwd: root, stdio: 'inherit' });
const list = path.join(out, 'texts');
fs.writeFileSync(list, cases.map(([kind, ts, text]) => `${kind} ${ts ? 'ts' : 'js'} ${Buffer.byteLength(text)}\n${text}\n`).join(''));
const lines = [];
while (lines.length < cases.length) {
  const most = Math.min(20_000, cases.length - lines.length);
  const from = lines.length;
  const run = spawnSync(bin, [list, String(from), String(most)], { encoding: 'utf8', maxBuffer: 1 << 30, timeout: 30_000 });
  const printed = run.stdout.split('\n').slice(0, -1);
  lines.push(...printed);
  if (lines.length < from + most) lines.push(`stopped: ${run.signal ?? run.status} ${run.stderr.split('\n').slice(0, 4).join(' ')}`);
}

const different = [];
const pinned = new Map();
const pin = (key, line, most) => {
  const list = pinned.get(key) ?? pinned.set(key, []).get(key);
  list.push(line);
  list.sort((a, b) => a[2].length - b[2].length || (a[2] < b[2] ? -1 : 1));
  if (list.length > most) list.pop();
};
cases.forEach((one, i) => {
  let want = expected(one);
  if (process.env.PIN && one[2].length < 300 && !one[2].includes('\0')) {
    // The shortest texts of each message (and what is before its place), and of each kind of node with its properties.
    if (want.startsWith('error')) pin(`${one[1]} ${want.replace(/\d+/g, '').replace(/'[^']*'|\/.*\//g, '')} ${one[2].slice(0, Number(want.split(' ')[1]) || 0).match(/[a-z]+|\W/g)?.at(-1)}`, [...one, want], 1);
    else for (const [node] of want.matchAll(/\((?:TS)?[A-Z]\w+ \d+ \d+(?: \w+=(?=\W))*/g)) pin(`${one[1]} ${node.replace(/\d+/g, '')}`, [...one, want], 1);
  }
  let got = lines[i];
  if (one[0] !== 'program' && got.startsWith(`error ${Buffer.byteLength(one[2])} `)) got = `error ${Buffer.byteLength(one[2])} eof`;
  if (want !== got) different.push([one, want, got]);
});
const shown = Number(process.env.SHOW ?? 60);
const kinds = new Map();
for (const [one, want, got] of different) {
  // One of each kind of difference first: the same messages, or the same place in the tree.
  let k = 0;
  while (k < want.length && want[k] === got[k]) k++;
  const key = want.startsWith('error') || got.startsWith('error') || got.startsWith('stopped')
    ? `${want.startsWith('error') ? want.replace(/\d+/g, '') : 'tree'} / ${got.startsWith('error') || got.startsWith('stopped') ? got.replace(/\d+/g, '') : 'tree'}`
    : `tree ${want.slice(want.lastIndexOf('(', k), k).split(' ')[0]} ${want.slice(Math.max(0, want.lastIndexOf(' ', k)), want.indexOf('=', k)).slice(0, 30)}`;
  if (!kinds.has(key)) kinds.set(key, []);
  kinds.get(key).push([one, want, got, k]);
}
for (const [key, list] of [...kinds].sort((a, b) => b[1].length - a[1].length).slice(0, shown)) {
  const [[kind, ts, text], want, got, k] = list.sort((a, b) => a[0][2].length - b[0][2].length)[0];
  console.log(`== ${list.length} ${key}\n   ${kind} ${ts ? 'ts' : 'js'} ${JSON.stringify(text.slice(0, 300))}\n   acorn ${want.slice(Math.max(0, k - 60), k + 160)}\n   port  ${got.slice(Math.max(0, k - 60), k + 160)}`);
}
if (process.env.PIN) {
  const all = new Map([...pinned.values()].flat().map(one => [JSON.stringify(one), one]));
  fs.writeFileSync(process.env.PIN, `[\n${[...all.keys()].sort().join(',\n')}\n]\n`);
  console.log(`${all.size} cases pinned`);
}
console.log(`${cases.length} texts, ${different.length} different, ${kinds.size} kinds`);
fs.rmSync(out, { recursive: true });
process.exit(different.length > Number(process.env.KNOWN ?? 0) ? 1 : 0);
