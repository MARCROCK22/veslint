// Writes tests/static_date_cases.json: what the reference Node gives for some dates in every time zone
// of rules/static_time_zones.v, for the static_date_test.v part of rules/rules_test.v.
//
//   node tools/gen_static_date_cases.mjs
//
// For each zone there are two digests (FNV-1a of 32 bits): the one of the texts of `instants` and the
// one of the times of `locals`, given as local times.
import { readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const table = /const js_time_zones = '([^']*)'/.exec(readFileSync(path.join(root, 'rules/static_time_zones.v'), 'utf8'))[1];
// A name of three or four letters is only good when the C library of the machine has it.
const names = table
  .split('\n')
  .flatMap(line => line.split('|')[0].split(' '))
  .filter(name => name.length > 4 || name === 'UTC')
  .sort();

let state = 2026;
const random = n => {
  // mulberry32
  state = (state + 0x6d2b79f5) >>> 0;
  let t = Math.imul(state ^ (state >>> 15), state | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return Math.floor((((t ^ (t >>> 14)) >>> 0) / 4294967296) * n);
};
const instants = [];
const between = (from, to) => Math.floor(Date.UTC(from, 0, 1) / 1000 + random((Date.UTC(to, 0, 1) - Date.UTC(from, 0, 1)) / 1000)) * 1000;
for (let i = 0; i < 40; i++) instants.push(between(1700, 1900));
for (let i = 0; i < 200; i++) instants.push(between(1900, 2040));
for (let i = 0; i < 40; i++) instants.push(between(2040, 2500));
// Around the changes to and from the daylight saving time.
for (let i = 0; i < 80; i++) instants.push(Date.UTC(1970 + random(120), [2, 3, 8, 9, 10][random(5)], 1 + random(31), random(24)));
instants.push(0, -1, 8.64e15, -8.64e15);
const locals = [];
for (let i = 0; i < 120; i++) locals.push([1880 + random(220), [2, 3, 8, 9, 10][random(5)], 1 + random(31), random(5), random(60)]);
// The constructor reads a year from 0 to 99 as one of 1900.
for (let i = 0; i < 40; i++) locals.push([(random(2) * 2 - 1) * (100 + random(3000)), random(12), 1 + random(31), random(24), random(60)]);

const digest = text => {
  let h = 0x811c9dc5;
  for (let i = 0; i < text.length; i++) h = Math.imul(h ^ text.charCodeAt(i), 0x01000193) >>> 0;
  return h.toString(16);
};
const zones = {};
for (const name of names) {
  process.env.TZ = name;
  zones[name] = [
    digest(instants.map(t => `${new Date(t)}`).join('\n')),
    digest(locals.map(fields => String(new Date(...fields).getTime())).join('\n')),
  ];
}
writeFileSync(path.join(root, 'tests/static_date_cases.json'), `${JSON.stringify({ node: process.version, instants, locals, zones })}\n`);
console.error(`${names.length} names of time zones, ${instants.length} instants, ${locals.length} local times`);
