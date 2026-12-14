// What RuleTester checks of a case of tests/rules/<rule>/upstream.json, shared by
// tests/rules/upstream_eslint.mjs (ESLint on the cases) and tools/gen_upstream_cases.mjs (which
// gives the cases of the React plugins the expectation that holds with typescript-eslint's parser).
import path from 'node:path';
import { createRequire } from 'node:module';

const NM = path.join(import.meta.dirname, '../../build/eval/spider-byte/node_modules');
const require = createRequire(path.join(NM, 'x.js'));
const SourceCodeFixer = require(path.join(NM, 'eslint/lib/linter/source-code-fixer.js'));
const { interpolate } = require(path.join(NM, 'eslint/lib/linter/interpolate.js'));

// The passes of fixes RuleTester makes: at most 10, each on the text the last one left
// (typescript-eslint's); ESLint's RuleTester, for the core rules, makes one.
export function fixPasses(linter, code, config, file, messages, maxPasses = 10) {
  const outputs = [];
  for (let pass = 0; pass < maxPasses && messages.length; pass++) {
    if (messages.some(m => m.fatal)) break;
    const fixed = SourceCodeFixer.applyFixes(code, messages);
    if (fixed.output === code) break;
    code = fixed.output;
    outputs.push(code);
    if (!fixed.fixed) break;
    messages = linter.verify(code, config, file);
  }
  return outputs;
}

export const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

// check says where what ESLint gave for a case (its messages and the texts its passes of fixes left)
// is not what the test expects, as RuleTester would: an empty list when it is. `ruleMessages` are the
// meta.messages of the rule, and `lastOutput` says that the test checks the text of the last pass.
export function check(c, messages, outputs, ruleMessages, lastOutput) {
  const problems = [];
  const say = text => problems.push(`${c.id}: ${text}`);
  if (c.kind === 'valid') {
    if (messages.length) say(`valid, but ${messages.length} problem(s): ${messages.map(m => m.messageId ?? m.message).join(', ')}`);
    return problems;
  }
  if (messages.some(m => m.fatal)) {
    say(`fatal: ${messages.find(m => m.fatal).message}`);
    return problems;
  }
  // An invalid case of @stylistic's tests (eslint-vitest-rule-tester) may give only its output: it
  // expects at least one problem.
  const expected = c.errors === undefined || typeof c.errors === 'number' ? null : c.errors;
  if (c.errors === undefined) {
    if (!messages.length) say('no problem, expected at least one');
  } else {
    const count = typeof c.errors === 'number' ? c.errors : c.errors.length;
    if (messages.length !== count) say(`${messages.length} problem(s), expected ${count}`);
  }
  if (expected) {
    expected.forEach((e, i) => {
      const m = messages[i];
      if (!m) return;
      if (typeof e === 'string') {
        if (m.message !== e) say(`error ${i}: message ${JSON.stringify(m.message)}, expected ${JSON.stringify(e)}`);
        return;
      }
      if ('messageId' in e && m.messageId !== e.messageId) say(`error ${i}: messageId ${m.messageId}, expected ${e.messageId}`);
      if ('message' in e && m.message !== e.message) say(`error ${i}: message ${JSON.stringify(m.message)}, expected ${JSON.stringify(e.message)}`);
      if ('data' in e && e.messageId && m.message !== interpolate(ruleMessages[e.messageId], e.data)) {
        say(`error ${i}: message ${JSON.stringify(m.message)}, the data expect ${JSON.stringify(interpolate(ruleMessages[e.messageId], e.data))}`);
      }
      for (const key of ['line', 'column', 'endLine', 'endColumn']) {
        if (key in e && m[key] !== e[key]) say(`error ${i}: ${key} ${m[key]}, expected ${e[key]}`);
      }
      if ('suggestions' in e) {
        const actual = m.suggestions ?? [];
        // `suggestions: 0` (unicorn) expects none; a number (RuleTester of ESLint 10) is how many there are.
        const wanted = typeof e.suggestions === 'number' ? Array.from({ length: e.suggestions }, () => ({})) : e.suggestions || [];
        if (actual.length !== wanted.length) say(`error ${i}: ${actual.length} suggestion(s), expected ${wanted.length}`);
        wanted.forEach((s, j) => {
          const a = actual[j];
          if (!a) return;
          if ('messageId' in s && a.messageId !== s.messageId) say(`error ${i} suggestion ${j}: messageId ${a.messageId}, expected ${s.messageId}`);
          if ('desc' in s && a.desc !== s.desc) say(`error ${i} suggestion ${j}: desc ${JSON.stringify(a.desc)}, expected ${JSON.stringify(s.desc)}`);
          if ('output' in s) {
            const output = SourceCodeFixer.applyFixes(c.code, [a]).output;
            if (output !== s.output) say(`error ${i} suggestion ${j}: output differs:\n${output}\n--- expected\n${s.output}`);
          }
        });
      }
    });
  }
  if ('output' in c) {
    if (c.output == null) {
      if (outputs.length && outputs[0] !== c.code) say('fixed, but the test expects no fix');
    } else if (typeof c.output === 'string' && lastOutput) {
      const final = outputs.length ? outputs.at(-1) : c.code;
      if (final !== c.output) say(`output differs: ${JSON.stringify(final)}\n--- expected\n${JSON.stringify(c.output)}`);
    } else if (typeof c.output === 'string') {
      if (!same(outputs, [c.output])) say(`output differs: ${JSON.stringify(outputs)}\n--- expected\n${JSON.stringify([c.output])}`);
    } else if (!same(outputs, c.output)) {
      say(`outputs differ: ${JSON.stringify(outputs)}\n--- expected\n${JSON.stringify(c.output)}`);
    }
  }
  return problems;
}
