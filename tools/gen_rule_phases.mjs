#!/usr/bin/env node
// gen_rule_phases.mjs: generates rules/rule_phases.v, the moment of ESLint's traversal in which each
// rule reports: of two reports at one position, the first is the one of the first event, and within
// an event the one of the rule the configuration has first (sort_rule_findings). Each rule runs in
// ESLint on its own fixtures (tests/rules, with tests/rules/eslint.reference.config.mjs), with its
// listeners wrapped to know which one calls `context.report`. The event of a rule that reports in
// several is the one with more reports. Those of .vue and .svelte files count only for the rules of
// their plugins and for a rule with no other: a rule that runs on a template too does it at the end of
// the program.
//   node tools/gen_rule_phases.mjs [JOBS]
// All the rules take about 20 minutes of two CPUs: what ESLint gives for the fixtures of a rule is
// kept in build/rule-phases, under the key of their text. It needs what tests/rules/reference.sh
// needs.
import { execFile } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const self = fileURLToPath(import.meta.url);
process.chdir(root);

// eventOf is the event of a report: `start`, the rule's `create` and the program's node; `enter T`
// and `exit T`, a node of type T on the way in and out; `end`, the end of the program.
function eventOf(event) {
  const key = event?.key;
  if (key === undefined || key === 'Program') return 'start';
  if (/^Program:exit|^onCodePathEnd$/.test(key) || !event.node) return 'end';
  return `${key.includes(':exit') || key.startsWith('onCodePath') ? 'exit' : 'enter'} ${event.node.type}`;
}

if (process.argv[2] === '--lint') await lint(process.argv.slice(3));
else await generate(Number(process.argv[2] ?? 2));

// lint runs ESLint on the files and prints the reports of each rule by phase.
async function lint(files) {
  const require = createRequire(path.resolve('build/eval/spider-byte/node_modules/eslint/package.json'));
  const { ESLint } = require('eslint');
  const { builtinRules } = require('eslint/use-at-your-own-risk');
  const config = (await import(path.join(root, 'tests/rules/eslint.reference.config.mjs'))).default;
  const counts = {};
  const otherCounts = {};
  // The sizes of the nodes of each type: how many, and the sum of the logarithms of their lengths.
  const allSizes = {};
  const wrap = (id, rule) => {
    const create = rule.create;
    rule.create = function (context) {
      let event;
      counts[id] ??= {};
      const isOther =
        (context.filename.endsWith('.vue') && !id.startsWith('vue/')) ||
        (context.filename.endsWith('.svelte') && !id.startsWith('svelte/'));
      const count = ((isOther ? otherCounts : counts)[id] ??= {});
      const sizes = (allSizes[id] ??= {});
      const own = Object.create(context, {
        report: {
          value(...args) {
            const name = eventOf(event);
            count[name] = (count[name] ?? 0) + 1;
            return context.report(...args);
          },
        },
      });
      const listeners = create.call(this, own) ?? {};
      return Object.fromEntries(
        Object.entries(listeners).map(([name, listener]) => [
          name,
          typeof listener !== 'function'
            ? listener
            : function (...args) {
                const outer = event;
                event = { key: name, node: args.find(arg => arg?.range) };
                if (event.node) {
                  const size = (sizes[event.node.type] ??= [0, 0]);
                  size[0]++;
                  size[1] += Math.log(1 + event.node.range[1] - event.node.range[0]);
                }
                try {
                  return listener.apply(this, args);
                } finally {
                  event = outer;
                }
              },
        ]),
      );
    };
  };
  const wanted = new Set(files.map(file => path.dirname(file).replace(/^tests\/rules\//, '')));
  const isWanted = id => [...wanted].some(dir => dir === id || dir.startsWith(`${id}/`));
  for (const [id, rule] of builtinRules) if (isWanted(id)) wrap(id, rule);
  const plugins = config.find(entry => entry.plugins).plugins;
  for (const [namespace, plugin] of Object.entries(plugins)) {
    for (const [name, rule] of Object.entries(plugin.rules)) {
      const id = `${namespace}/${name}`;
      if (isWanted(id) && typeof rule === 'object') wrap(id, rule);
    }
  }
  const eslint = new ESLint({ overrideConfigFile: path.join(root, 'tests/rules/eslint.reference.config.mjs') });
  for (const file of files) {
    try {
      await eslint.lintFiles([file]);
    } catch (error) {
      console.error(`${file}: ${String(error?.message ?? error).split('\n')[0]}`);
    }
  }
  process.stdout.write(`\n@@${JSON.stringify(Object.fromEntries(Object.keys(counts).map(id => [id, { count: counts[id], otherCount: otherCounts[id] ?? {}, sizes: allSizes[id] }])))}`);
}

async function generate(jobs) {
  const cache = 'build/rule-phases';
  fs.mkdirSync(cache, { recursive: true });
  // The directory of a rule is the one with an expected.txt, and its path is the rule's id.
  const all = fs.readdirSync('tests/rules', { recursive: true }).filter(file => !file.includes('node_modules'));
  // The rules of files in other languages (css/*) are out: their findings are not in this order.
  const isCases = file => /^cases\.(tsx?|vue|svelte)$/.test(path.basename(file));
  const rules = all
    .filter(file => path.basename(file) === 'expected.txt')
    .map(file => path.dirname(file))
    .filter(rule => all.some(file => file.startsWith(`${rule}/`) && isCases(file)))
    .sort();
  const results = {};
  const missing = [];
  for (const rule of rules) {
    const files = all.filter(file => file.startsWith(`${rule}/`) && fs.statSync(`tests/rules/${file}`).isFile()).sort();
    const hash = createHash('sha1');
    for (const file of files) hash.update(file).update(fs.readFileSync(`tests/rules/${file}`));
    const entry = `${cache}/${hash.digest('hex')}.json`;
    const cases = files.filter(isCases).map(file => `tests/rules/${file}`);
    if (fs.existsSync(entry)) results[rule] = JSON.parse(fs.readFileSync(entry, 'utf8'));
    else missing.push({ rule, entry, cases });
  }
  console.log(`ESLint runs ${missing.length} of the ${rules.length} rules (the others: ${cache})`);
  // At most 15 files in a process: typescript-eslint keeps a program for each directory.
  const groups = [];
  for (const item of missing) {
    const last = groups.at(-1);
    if (last && last.flatMap(one => one.cases).length + item.cases.length <= 15) last.push(item);
    else groups.push([item]);
  }
  await Promise.all(
    Array.from({ length: jobs }, async () => {
      for (let group = groups.shift(); group; group = groups.shift()) {
        const files = group.flatMap(item => item.cases);
        const out = await new Promise(resolve =>
          execFile(process.execPath, [self, '--lint', ...files], { maxBuffer: 1 << 28 }, (error, stdout, stderr) => {
            // A file ESLint fails on, or the end of the process.
            if (error || stderr !== '') console.error(stderr.slice(-2000));
            resolve(stdout);
          }),
        );
        const given = JSON.parse(out.split('\n@@')[1] ?? 'null');
        if (given === null) throw new Error(`no results for ${files.join(' ')}`);
        for (const { rule, entry } of group) {
          results[rule] = given[rule] ?? { count: {}, sizes: {} };
          fs.writeFileSync(entry, JSON.stringify(results[rule]));
        }
      }
    }),
  );
  const types = {};
  for (const { sizes } of Object.values(results)) {
    for (const [type, [n, length]] of Object.entries(sizes)) {
      const sum = (types[type] ??= [0, 0]);
      sum[0] += n;
      sum[1] += length;
    }
  }
  const events = {};
  const order = Object.keys(types).sort((a, b) => types[b][1] / types[b][0] - types[a][1] / types[a][0] || (a < b ? -1 : 1));
  for (const [id, { count: own, otherCount = {} }] of Object.entries(results)) {
    const count = Object.keys(own).length > 0 ? own : otherCount;
    // A selector that matches the program too (`*:exit`).
    for (const [event, as] of [['enter Program', 'start'], ['exit Program', 'end']]) {
      if (event in count) count[as] = (count[as] ?? 0) + count[event];
      delete count[event];
    }
    const most = Math.max(...Object.values(count), 0);
    if (most > 0) events[id] = Object.keys(count).sort().find(event => count[event] === most);
  }
  // The rules of the React Compiler all report when they are made, the ones without findings here too.
  for (const id of rules) if (id.startsWith('react-hooks/')) events[id] ??= 'start';
  const used = new Set(Object.values(events).map(event => event.split(' ')[1]));
  const lines = Object.keys(events).sort().map(id => `\t'${id}': '${events[id]}'`);
  fs.writeFileSync(
    'rules/rule_phases.v',
    `// Generated by tools/gen_rule_phases.mjs. Do not edit it by hand.
module rules

// rule_events is the event of ESLint's traversal in which each rule reports: 'start', the start of
// the program; 'enter T' and 'exit T', a node of type T on the way in and on the way out; 'end',
// the end of the program.
const rule_events = {
${lines.join('\n')}
}

// event_node_types are the types of those nodes, from the ones with the longest text (on average, in
// the fixtures of tests/rules) to the ones with the shortest: of two nodes that start at one place,
// the longer one is entered first and left last.
const event_node_types = [
${order.filter(type => used.has(type)).map(type => `\t'${type}',`).join('\n')}
]
`,
  );
  // A rule with findings on its fixtures reports in some event: without one, its fixtures miss a
  // package (tests/rules/seyfert/setup.sh) or ESLint failed on them.
  const lost = rules.filter(rule => !(rule in events) && fs.readFileSync(`tests/rules/${rule}/expected.txt`, 'utf8').trim() !== '');
  if (lost.length > 0) {
    console.error(`no event for ${lost.join(', ')}, which have findings on their fixtures`);
    process.exitCode = 1;
  }
  const several = Object.values(results).filter(({ count }) => Object.keys(count).length > 1);
  console.log(`${lines.length} rules, ${several.length} that report in several events`);
}
