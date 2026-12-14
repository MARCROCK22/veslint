// tools/gen_doc_comment_cases.mjs [SEED [COUNT]] > tests/doc_comment_cases.json: random block comments
// and the tags eslint-plugin-import-x 4.20.1 (of build/upstream/import-x) reads in them (parseComment,
// over comment-parser), for importx/doc_comment_test.v. The committed file is the one of no arguments.
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { maybe, pick, random, seed } from './resolver_trees.mjs';

const script = fileURLToPath(import.meta.url);
const lib = path.join(path.dirname(script), '..', 'build/upstream/import-x/node_modules/eslint-plugin-import-x/lib');
const { parseComment } = await import(path.join(lib, 'core/module-doc.js'));

const words = ['a', 'b.c', 'use', 'please', '{string}', '{a', '}', '{', '[x]', '[x=1]', '[x="a b"]', "[x=it's", '[a = b => c]', 'x=1', 'x==1', '=', 'x=', '=>', '"a b"', '"', "don't", '`c`', '```', '@see', '@x/y', 'Café', 'π=1', '-', '*', '[', ']', '[]', '[=1]', '[a=]', '{{a: b}}', 'x=y=z', ' ', '　z', '🎉', '[x=1==2]', 'a.b=c', '{}', '//', '.'];
const tags = ['@deprecated', '@deprecated', '@module', '@param', '@return', '@x/y', '@', '@deprecated:', '@é'];
const line = () => {
  const out = [];
  if (maybe(0.5)) out.push(pick(tags));
  for (let i = Math.floor(random() * 6); i > 0; i--) out.push(pick(words));
  return `${pick(['', ' ', ' * ', ' * ', ' * ', '* ', '*', ' *\t', ' *   ', ' ** '])}${out.join(pick([' ', ' ', '  ', '\t']))}${pick(['', '', ' '])}`;
};
const [seedText = '1', countText = '2000'] = process.argv.slice(2);
seed(Number(seedText));
const cases = [];
for (let i = 0; i < Number(countText); i++) {
  const text = Array.from({ length: 1 + Math.floor(random() * 6) }, line).join(pick(['\n', '\n', '\r\n'])).replaceAll('*/', '* /');
  let found = [];
  try {
    found = parseComment(text).tags.map(({ tag, description }) => [tag, description]);
  } catch {
    found = null;
  }
  cases.push([text, found]);
}
process.stdout.write(`[\n${cases.map(item => JSON.stringify(item)).join(',\n')}\n]\n`);
