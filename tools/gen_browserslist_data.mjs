// Dev-time: writes browserslist/data.v, the data browserslist reads from its dependencies, and
// rules/unicorn_no_unnecessary_polyfills_data.v, that of core-js-compat, from the packages that
// build/eval/spider-byte has (eslint-plugin-unicorn's). `node tools/gen_browserslist_data.mjs`
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const modules = path.join(root, 'build/eval/spider-byte/node_modules');
const require = createRequire(path.join(modules, 'eslint-plugin-unicorn/package.json'));
const version = name => `${name} ${JSON.parse(fs.readFileSync(path.join(modules, name, 'package.json'), 'utf8')).version}`;
const literal = text => {
  assert(!/['\\$]/.test(text), 'a character that a V string escapes');
  return `'${text}'`;
};
const constant = (comment, name, text) => `// ${comment.replaceAll('\n', '\n// ')}\nconst ${name} = ${literal(text)}\n`;

// --- browserslist ------------------------------------------------------------------------------

const browserslist = require('browserslist');
const reader = require('browserslist/node');
const baseline = require('baseline-browser-mapping');
const electron = require('electron-to-chromium/versions');
const schedule = require('node-releases/data/release-schedule/release-schedule.json');
const { data } = browserslist;
const names = Object.keys(data);

// A line of each browser: its name, how many versions are released, the versions, the date of each
// (in the order of the keys) and its global usage (no number for a 0).
const usageOf = (usage, name) => Object.entries(usage).filter(([key]) => key.startsWith(`${name} `)).map(([key, value]) => [key.slice(name.length + 1), value]);
const agents = names.map(name => {
  const { versions, released, releaseDate } = data[name];
  assert.deepEqual(versions.slice(0, released.length), released);
  assert(versions.every(v => /^[\w.-]+$/.test(v)));
  assert(usageOf(browserslist.usage.global, name).every(([, value]) => /^\d+(?:\.\d+)?$/.test(String(value))));
  return [
    name, released.length, versions.join(' '),
    Object.entries(releaseDate).map(([v, date]) => `${v}:${date ?? ''}`).join(' '),
    usageOf(browserslist.usage.global, name).map(([v, value]) => (value ? `${v}:${value}` : v)).join(' '),
  ].join('|');
});

// The regions: a unit, and for each browser of `regionBrowsers` the versions with data. Each has how
// many versions after the last one it is (a letter from `a` = 1 to `Z` = 52, or its index in
// parentheses) and how many times the unit its usage is, rounded to 5 decimals, or `=` and the usage.
const rounded = (times, unit) => Math.floor(times * unit * 1e5 + 0.5) / 1e5;
function unitOf(values) {
  const sorted = [...new Set(values)].filter(value => value > 0).sort((a, b) => a - b);
  if (sorted.length === 0) return 0;
  for (let times = 1; times <= 60; times++) {
    let low = (sorted[0] - 0.000005) / times;
    let high = (sorted[0] + 0.000005) / times;
    let fits = true;
    for (const value of sorted) {
      const k = Math.round(value / ((low + high) / 2));
      const from = Math.max(low, (value - 0.000005) / k);
      const to = Math.min(high, (value + 0.000005) / k);
      if (from < to) { low = from; high = to; } else { fits = false; break; }
    }
    const unit = Number(((low + high) / 2).toPrecision(12));
    if (fits && sorted.every(value => rounded(Math.round(value / unit), unit) === value)) return unit;
  }
  return 0;
}
const usage = {};
let regionBrowsers;
let literals = 0;
const regions = fs.readdirSync(path.join(modules, 'caniuse-lite/data/regions')).map(file => {
  const code = file.replace('.js', '');
  reader.loadCountry(usage, code, data);
  const keys = [...new Set(Object.keys(usage[code]).map(key => key.split(' ')[0]))];
  regionBrowsers ??= keys;
  assert.deepEqual(keys, regionBrowsers);
  // The rare browsers can have more decimals: their usage is written out.
  const values = Object.values(usage[code]).filter(value => value != null);
  let unit = unitOf(values);
  if (!unit) {
    const some = values.filter(value => /^\d+(?:\.\d{1,5})?$/.test(String(value)));
    unit = unitOf(some) || 0.00001;
  }
  const parts = keys.map(name => {
    let last = -1;
    return usageOf(usage[code], name).filter(([, value]) => value != null).map(([v, value]) => {
      const index = data[name].versions.indexOf(v);
      assert(index >= 0);
      const after = index - last;
      last = index;
      const place = after >= 1 && after <= 52 ? String.fromCharCode(after <= 26 ? 96 + after : 38 + after) : `(${index})`;
      const times = Math.round(value / unit);
      if (rounded(times, unit) === value) return place + times;
      literals++;
      assert(/^[\d.]+$/.test(String(value)));
      return `${place}=${value}`;
    }).join('');
  });
  return `${code} ${unit} ${parts.join('|')}`;
});

// The features: for each browser the letter of each version (`y` supported, `a` partially, `n` not,
// `u` without data), each with how many have it but the last one.
const featureKeys = new Map();
const features = fs.readdirSync(path.join(modules, 'caniuse-lite/data/features')).map(file => {
  const name = file.replace('.js', '');
  const cache = {};
  reader.loadFeature(cache, name);
  const keys = Object.keys(cache[name]);
  const runs = keys.map(browser => {
    const flags = cache[name][browser];
    assert(Object.keys(flags).every(v => data[browser].versions.includes(v)));
    const letters = data[browser].versions.map(v => (flags[v] === undefined ? 'u' : flags[v].includes('y') ? 'y' : flags[v].includes('a') ? 'a' : 'n')).join('');
    return letters.replaceAll(/(.)\1*/g, (run, letter, at) => (at + run.length === letters.length ? letter : letter + run.length));
  });
  const all = keys.length === names.length;
  const order = keys.join(' ');
  assert.equal(featureKeys.get(all) ?? order, order);
  featureKeys.set(all, order);
  return `${all ? '' : '*'}${name} ${runs.join(' ')}`;
});

// Baseline: for each browser, from which day (since 1970) each version is the first with all of it.
const caniuse = {
  chrome: 'chrome', chrome_android: 'and_chr', edge: 'edge', firefox: 'firefox', firefox_android: 'and_ff', safari: 'safari', safari_ios: 'ios_saf',
  webview_android: 'android', samsunginternet_android: 'samsung', opera_android: 'op_mob', opera: 'opera', uc_android: 'and_uc', qq_android: 'and_qq', kai_os: 'kaios',
};
const isDownstream = name => Object.keys(caniuse).indexOf(name) >= 7;
const since = Object.fromEntries(Object.keys(caniuse).map(name => [name, []]));
let lastDay = 0;
for (const { date, browsers } of baseline.getTimeline({ includeDownstreamBrowsers: true, includeKaiOS: true })) {
  const day = Date.parse(date) / 86400000;
  assert(day > lastDay && Number.isInteger(day));
  lastDay = day;
  for (const { browser, version: v } of browsers) since[browser]?.push([day, v]);
}
for (let i = 0; i < 400; i++) {
  const day = 16645 + Math.floor((i / 400) * (lastDay - 16645 + 10));
  const expected = baseline.getCompatibleVersions({ targetYear: undefined, widelyAvailableOnDate: new Date(day * 86400000 + 10).toISOString(), includeDownstreamBrowsers: true, includeKaiOS: true, suppressWarnings: true }).filter(({ browser }) => caniuse[browser]);
  const at = new Date(day * 86400000 + 10);
  at.setMonth(at.getMonth() - 30);
  if (at < new Date('2015-07-29')) continue;
  const found = Object.keys(caniuse).map(name => [name, since[name].findLast(([from]) => from * 86400000 <= at.getTime())?.[1]]).filter(([, v]) => v !== undefined);
  assert.deepEqual(found, expected.map(({ browser, version: v }) => [browser, v]));
}

const generated = 'Generated by tools/gen_browserslist_data.mjs';
fs.writeFileSync(
  path.join(root, 'browserslist/data.v'),
  [
    'module browserslist\n',
    `// ${generated}: do not edit. The data of ${version('browserslist')},\n// from ${['caniuse-lite', 'electron-to-chromium', 'node-releases', 'baseline-browser-mapping'].map(version).join(',\n// ')}.\n// The data of caniuse-lite is that of https://caniuse.com, under the license CC BY 4.0.\n`,
    constant('The Firefox ESR.', 'firefox_esr', browserslist.versionAliases.firefox.esr),
    constant('The versions of Node.js, from the oldest.', 'node_versions', browserslist.nodeVersions.join(' ')),
    constant('The major versions of Node.js with the days their support starts and ends.', 'node_schedule', Object.entries(schedule).map(([name, { start, end }]) => {
      assert(/^v[\d.]+$/.test(name) && /^\d{4}-\d\d-\d\d$/.test(start) && /^\d{4}-\d\d-\d\d$/.test(end));
      return `${name.slice(1)}:${start}:${end}`;
    }).join(' ')),
    constant('The versions of Electron with their Chrome.', 'electron_versions', Object.entries(electron).map(entry => entry.join(':')).join(' ')),
    constant('A line of each browser: its name, how many versions are released, the versions, the date of each in\nseconds and its global usage, none for 0.', 'agents_table', agents.join('\n')),
    constant('A line of each browser: whether it is a downstream one, and from which day each version is the first one\nwith all of Baseline.', 'baseline_table', Object.entries(caniuse).map(([name, own]) => `${own} ${isDownstream(name) ? 'downstream' : 'core'} ${since[name].map(([day, v]) => `${day}:${v}`).join(' ')}`).join('\n')),
    constant('The browsers of the features.', 'feature_browsers', featureKeys.get(true)),
    constant('The browsers of the features that start with `*`.', 'feature_browsers_short', featureKeys.get(false)),
    constant('A line of each feature: for each browser, the letters of its versions (`y` supported, `a` partially, `n`\nnot, `u` without data), each with how many have it but the last.', 'features_table', features.join('\n')),
    constant('The browsers of the regions.', 'region_browsers', regionBrowsers.join(' ')),
    constant('A line of each region: its unit, and for each browser the versions with data. Each has how many versions\nafter the last one it is (`a` is 1 and `Z` 52, or its index in parentheses), and how many times the\nunit its usage is, or `=` and the usage.', 'regions_table', regions.join('\n')),
  ].join('\n'),
);
console.log(`${names.length} browsers, ${regions.length} regions (${literals} usages written out), ${features.length} features`);

// --- core-js-compat ----------------------------------------------------------------------------

const compat = require('core-js-compat');
const external = require('core-js-compat/external');
const ids = Object.keys(compat.data);
assert.deepEqual(ids, compat.modules);
// The names of engines its targets-parser.js can give.
const parser = fs.readFileSync(path.join(modules, 'core-js-compat/targets-parser.js'), 'utf8');
const engines = [.../validTargets = new Set\(\[([^\]]*)]/.exec(parser)[1].matchAll(/'([^']*)'/g)].map(match => match[1]);
const rowOf = versions => engines.map(engine => versions[engine] ?? '-').join(' ');
const rows = [...new Set(ids.map(id => rowOf(compat.data[id])))];
const extra = [...new Set(Object.values(compat.entries).flat())].filter(id => !ids.includes(id));
const all = [...ids, ...extra];
const lists = [];
const listIndexes = new Map();
let previous = '';
const entries = Object.entries(compat.entries).map(([name, features]) => {
  const indexes = features.map(id => all.indexOf(id));
  const runs = [];
  for (let i = 0; i < indexes.length;) {
    let j = i;
    while (indexes[j + 1] === indexes[j] + 1) j++;
    runs.push(i === j ? indexes[i] : `${indexes[i]}-${indexes[j]}`);
    i = j + 1;
  }
  const list = runs.join(',');
  assert(list);
  if (!listIndexes.has(list)) {
    listIndexes.set(list, lists.length);
    lists.push(list);
  }
  let shared = 0;
  while (shared < 35 + 26 && name[shared] === previous[shared] && shared < name.length) shared++;
  previous = name;
  const letter = shared < 10 ? String(shared) : String.fromCharCode(shared < 36 ? 87 + shared : 29 + shared);
  assert(/^[\w./-]+$/.test(name));
  return `${letter}${name.slice(shared)} ${listIndexes.get(list)}`;
});
fs.writeFileSync(
  path.join(root, 'rules/unicorn_no_unnecessary_polyfills_data.v'),
  [
    'module rules\n',
    `// ${generated}: do not edit. The data of\n// ${version('core-js-compat')} for unicorn/no-unnecessary-polyfills.\n`,
    constant('The engines of the columns of unnup_versions.', 'unnup_engines', engines.join(' ')),
    constant('The versions of the engines that have some features, `-` for none.', 'unnup_versions', rows.join('\n')),
    constant('The features, each with its line of unnup_versions; the ones without are only in the entries.', 'unnup_features', [...ids.map(id => `${id} ${rows.indexOf(rowOf(compat.data[id]))}`), ...extra].join('\n')),
    constant('The versions of the engines with modules (`esmodules`).', 'unnup_modules', rowOf(external.modules)),
    constant('Lists of features by their line in unnup_features.', 'unnup_lists', lists.join('\n')),
    constant('The entries of core-js, each with its line of unnup_lists. The first character is how many of the entry\nbefore it starts with (`a` is 10 and `A` 36).', 'unnup_entries', entries.join('\n')),
  ].join('\n'),
);
console.log(`${ids.length} features and ${extra.length} without data, ${rows.length} rows, ${entries.length} entries, ${lists.length} lists, ${engines.length} engines`);
