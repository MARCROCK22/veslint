// cross_eslint.mjs CONFIG FILE...: lints each file on its own with ESLint's API, so that a rule
// that throws on one file is only lost there: the file is linted again without it, and the results
// have one more problem of the rule `crash`, which names the rule and what it threw. Prints ESLint's
// JSON results.
import { createRequire } from 'node:module';
import path from 'node:path';
const require = createRequire(path.resolve('build/eval/spider-byte/node_modules/eslint/package.json'));
const { ESLint } = require('eslint');
const [config, ...files] = process.argv.slice(2);
// What a rule prints (a rule of eslint-plugin-react warns that it is deprecated) is not part of the JSON.
console.log = console.error;
const linters = new Map();
const linterWithout = rules => {
  const key = rules.join(' ');
  if (!linters.has(key)) {
    linters.set(key, new ESLint({ overrideConfigFile: config, ...(rules.length ? { overrideConfig: { rules: Object.fromEntries(rules.map(rule => [rule, 'off'])) } } : {}) }));
  }
  return linters.get(key);
};
const crash = (message, fatal) => ({ ruleId: 'crash', severity: 2, line: 0, column: 0, message, ...(fatal ? { fatal: true } : { messageId: 'crash' }) });
// typescript-eslint's consistent-type-imports keeps the imports of a file in an object by their source: one
// from '__proto__' leaves properties in Object.prototype, with which the options of the rules are not valid for
// the files after it.
const cleanPrototype = () => {
  for (const key of Object.keys(Object.prototype)) delete Object.prototype[key];
};
const results = [];
for (const file of files) {
  const without = [];
  const crashes = [];
  for (;;) {
    cleanPrototype();
    try {
      const [result] = await linterWithout(without).lintFiles([file]);
      results.push(crashes.length ? { ...result, messages: [...crashes, ...result.messages] } : result);
      break;
    } catch (error) {
      const text = String(error?.message ?? error);
      const message = text.split('\n')[0];
      const rule = /Rule: "([^"]+)"/.exec(text)?.[1];
      if (!rule || without.includes(rule)) {
        results.push({ filePath: path.resolve(file), messages: [crash(`${rule ?? 'unknown'}: ${message}`, true)] });
        break;
      }
      without.push(rule);
      crashes.push(crash(`${rule}: ${message}`, false));
    }
  }
}
process.stdout.write(JSON.stringify(results));
