// Generates tests/regexp_cases.json for the tests of refa/, regexp_ast/ and scslre/: what refa,
// regexp-ast-analysis and scslre (the ones eslint-plugin-regexp uses, from
// build/upstream/plugins-new/node_modules) say of many patterns. The answers of one function for
// all the nodes of a pattern are written as text, and the file has the FNV-1a hash of that text.
// The patterns are the ones of tests/regexp_patterns.json.
// Dev-time only: run `node tools/gen_regexp_cases.mjs [<output>]`. With PATTERNS=<file> the patterns
// are the ones of that file ([pattern, flags] each); with SHOW=<function> the texts are printed.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const root = path.resolve(import.meta.dirname, '..');
const modules = path.join(root, 'build/upstream/plugins-new/node_modules');
const require = createRequire(path.join(modules, 'eslint-plugin-regexp/package.json'));
const RAA = require('regexp-ast-analysis');
const { CharBase, DFA, JS, NFA, Transformers, isDisjointWith, combineTransformers, transform } = require('refa');
const { analyse } = require('scslre');
const { RegExpParser, visitRegExpAST } = require('@eslint-community/regexpp');

const fnv = text => {
  let hash = 0x811c9dc5;
  for (const byte of Buffer.from(text)) hash = Math.imul(hash ^ byte, 0x01000193) >>> 0;
  return hash.toString(16);
};
const hex = n => n.toString(16);
const chars = set => `${set.ranges.map(r => (r.min === r.max ? hex(r.min) : `${hex(r.min)}-${hex(r.max)}`)).join(' ')}`;
const word = w => w.map(chars).join('|');
const uset = set => `${chars(set.chars)}${set.accept.isEmpty ? '' : ` {${set.accept.wordSets.map(word).join('; ')}}`}`;
const bit = b => (b ? '1' : '0');
const look = l => `${chars(l.char)} ${bit(l.edge)}${bit(l.exact)}`;
const consumed = c => `${chars(c.char)} ${bit(c.empty)}${bit(c.exact)}${c.empty ? ` (${look(c.look)})` : ''}`;
const num = n => (n === Infinity ? 'inf' : String(n));
const DIRS = ['ltr', 'rtl'];

const answersOf = (pattern, flagsText) => {
  const ast = new RegExpParser({ ecmaVersion: 2025 }).parseLiteral(`/${pattern}/${flagsText}`);
  const flags = RAA.toCache(ast.flags);
  const nodes = [];
  const add = node => nodes.push(node);
  visitRegExpAST(ast.pattern, {
    onAlternativeEnter: add, onAssertionEnter: add, onBackreferenceEnter: add, onCapturingGroupEnter: add,
    onCharacterEnter: add, onCharacterClassEnter: add, onCharacterClassRangeEnter: add, onCharacterSetEnter: add,
    onClassIntersectionEnter: add, onClassSubtractionEnter: add, onClassStringDisjunctionEnter: add,
    onExpressionCharacterClassEnter: add, onGroupEnter: add, onPatternEnter: add, onQuantifierEnter: add, onStringAlternativeEnter: add,
  });
  const inClass = node => RAA.hasSomeAncestor(node, a => a.type.startsWith('Class') || a.type.startsWith('CharacterClass') || a.type.startsWith('ExpressionCharacterClass'));
  const isSet = node => /^(Character|CharacterClass|CharacterClassRange|CharacterSet|Class\w+|ExpressionCharacterClass|StringAlternative)$/.test(node.type);
  const sets = nodes.filter(isSet);
  const elements = nodes.filter(node => node.type !== 'Pattern' && !inClass(node));
  const parents = nodes.filter(node => node.alternatives && !isSet(node));
  const out = {};
  const each = (name, list, make) => {
    const lines = [];
    for (const item of list) lines.push(make(item));
    out[name] = lines.join('\n');
  };
  each('sets', sets, n => `${uset(RAA.toUnicodeSet(n, flags))} ${bit(RAA.matchesAllCharacters(n, flags))}${bit(RAA.matchesNoCharacters(n, flags))}${bit(RAA.hasStrings(n, flags))}`);
  each('lengths', [...elements, ...sets.filter(inClass)], n => {
    const range = RAA.getLengthRange(n, flags);
    return `${bit(RAA.isZeroLength(n, flags))}${bit(RAA.isPotentiallyZeroLength(n, flags))}${bit(RAA.isEmpty(n, flags))}${bit(RAA.isPotentiallyEmpty(n, flags))}${bit(RAA.isLengthRangeMinZero(n, flags))} ${num(range.min)} ${num(range.max)}`;
  });
  each('elements', elements, n => {
    const all = RAA.getConsumedChars(n, flags);
    const back = n.type === 'Backreference' ? ` ${bit(RAA.isEmptyBackreference(n, flags))}${bit(RAA.isStrictBackreference(n))}` : '';
    const group = n.type === 'CapturingGroup' ? ` ${RAA.getCapturingGroupNumber(n)}` : '';
    return `${chars(all.chars)} ${bit(all.exact)} ${RAA.getMatchingDirection(n)} ${num(RAA.getEffectiveMaximumRepetition(n))}${back}${group}`;
  });
  each('first', elements, n => DIRS.map(dir => `${consumed(RAA.getFirstConsumedChar(n, dir, flags))} / ${consumed(RAA.getFirstConsumedCharAfter(n, dir, flags))}`).join(' // '));
  const alternatives = elements.filter(node => node.type === 'Alternative');
  each('prefixes', alternatives, n => DIRS.map(dir => [0, 1, 2, 3, 4, 5, 6, 7].map(bits => word(RAA.getLongestPrefix(n, dir, flags, { includeAfter: !!(bits & 1), onlyInside: !!(bits & 2), looseGroups: !!(bits & 4) }))).join('; ')).join(' // '));
  each('reorder', parents, n => {
    const list = n.alternatives;
    let pairs = '';
    for (let i = 0; i + 1 < Math.min(list.length, 20); i++) pairs += bit(RAA.canReorder([list[i], list[i + 1]], flags, { matchingDirection: 'unknown' }));
    return `${bit(RAA.canReorder(list, flags))}${bit(RAA.canReorder(list, flags, { ignoreCapturingGroups: true }))} ${pairs}`;
  });
  each('base', [0], () => new CharBase(sets.map(n => RAA.toUnicodeSet(n, flags).chars)).sets.map(chars).join('; '));
  return { ...out, ...refaAnswers(ast, elements), ...scslreAnswers(ast) };
};

// --- refa

const tree = node => {
  const list = nodes => nodes.map(tree).join('|');
  switch (node.type) {
    case 'Expression': return `<${list(node.alternatives)}>`;
    case 'Alternation': return `(${list(node.alternatives)})`;
    case 'Assertion': return `(?${node.kind === 'ahead' ? '' : '<'}${node.negate ? '!' : '='}${list(node.alternatives)})`;
    case 'Quantifier': return `(${list(node.alternatives)}){${num(node.min)},${num(node.max)}}${node.lazy ? '?' : ''}`;
    case 'Concatenation': return node.elements.map(tree).join(' ');
    case 'CharacterClass': return `[${chars(node.characters)}]`;
    default: return '#';
  }
};
const attempt = make => {
  try {
    return make();
  } catch {
    return '!';
  }
};
// The nodes of an automaton in the order of a breadth-first search, with their links.
const automaton = fa => {
  const iter = fa.transitionIterator();
  const ids = new Map([[iter.initial, 0]]);
  const lines = [];
  for (const node of ids.keys()) {
    const links = [...iter.getOut(node)].map(([to, set]) => {
      if (!ids.has(to)) ids.set(to, ids.size);
      return `${ids.get(to)}[${chars(set)}]`;
    });
    lines.push(`${iter.isFinal(node) ? '*' : ''}${links.join(',')}`);
  }
  return lines.join(';');
};
const both = { ignoreAmbiguity: true, ignoreOrder: true };

const refaAnswers = (ast, elements) => {
  const parser = JS.Parser.fromAst(ast);
  const flags = ast.flags;
  const source = e => attempt(() => JS.toLiteral(e, { flags }).source);
  const MODES = [
    { assertions: 'parse', backreferences: 'disable' },
    { assertions: 'parse', backreferences: 'unknown' },
    { assertions: 'throw', backreferences: 'throw', maxNodes: 1000 },
    { assertions: 'unknown', backreferences: 'disable', maxBackreferenceWords: 4, maxNodes: 1000 },
  ];
  const parse = (node, mode) => parser.parseElement(node, MODES[mode]).expression;
  const list = [...elements.filter(n => n.type === 'Alternative').slice(0, 6), ...elements.filter(n => n.type === 'Quantifier').slice(0, 3)];
  const out = {};
  const each = (name, make) => {
    out[name] = list.map(make).join('\n');
  };
  each('parse', n => MODES.map((_, mode) => attempt(() => tree(parse(n, mode)))).join(' // '));
  each('literal', n => attempt(() => source(parse(n, 0))));
  each('simplify', n => attempt(() => {
    const e = transform(Transformers.simplify(both), parse(n, 0));
    const first = `${tree(e)} // ${source(e)}`;
    const rest = combineTransformers([Transformers.inline(both), Transformers.removeDeadBranches(both), Transformers.replaceAssertions({ ...both, replacement: 'empty-set' })]);
    return `${first} // ${tree(transform(rest, e))}`;
  }));
  const automata = list.map(n => attempt(() => NFA.fromRegex(parse(n, 1), { maxCharacter: parser.maxCharacter }, { assertions: 'disable', unknowns: 'disable' }))).filter(a => a !== '!');
  out.nfa = automata.map(automaton).join('\n');
  const dfa = (fa, max = 1000) => DFA.fromFA(fa, new DFA.LimitedNodeFactory(max));
  const regex = fa => attempt(() => source(fa.toRegex()));
  out.dfa = automata.map(a => attempt(() => {
    const d = dfa(a);
    const first = automaton(d);
    d.minimize();
    return `${first} // ${automaton(d)} // ${d.countNodes() > 40 ? '' : `${regex(d)} // ${regex(a)}`}`;
  })).join('\n');
  out.pairs = automata.slice(1).map((b, i) => attempt(() => {
    const a = automata[i];
    const disjoint = isDisjointWith(a, b);
    const common = NFA.fromIntersection(a, b);
    const all = a.copy();
    all.union(b);
    const sequence = a.copy();
    sequence.append(b);
    const more = b.copy();
    more.quantify(0, 1);
    sequence.append(more);
    sequence.append(NFA.all({ maxCharacter: parser.maxCharacter }));
    const x = DFA.fromIntersection(a, b, new DFA.LimitedNodeFactory(1000));
    const y = dfa(a);
    x.minimize();
    y.minimize();
    return `${bit(disjoint)} ${automaton(common)} ${automaton(all)} ${automaton(sequence)} ${bit(x.structurallyEqual(y))} ${common.countNodes() > 40 ? '' : regex(common)}`;
  })).join('\n');
  return out;
};

// --- scslre

const scslreAnswers = ast => {
  const lines = [true, false].map(assumeRejectingSuffix => analyse({ pattern: ast.pattern, flags: ast.flags }, { assumeRejectingSuffix }).reports.map(r => {
    const nodes = r.type === 'Trade' ? [r.startQuant, r.endQuant] : r.type === 'Self' ? [r.quant, r.parentQuant] : [r.quant];
    return `${r.type} ${nodes.map(n => n.start).join(' ')} [${chars(r.character.set)}] ${bit(r.exponential)} ${attempt(() => r.fix()?.source ?? '-')}`;
  }).join('\n'));
  return { scslre: lines.join('\n\n') };
};

// json2 refuses lone surrogates
const patterns = JSON.parse(fs.readFileSync(process.env.PATTERNS ?? path.join(root, 'tests/regexp_patterns.json'), 'utf8')).filter(p => p[0].isWellFormed());
const cases = [];
let skipped = 0;
for (const [pattern, flags] of patterns) {
  let answers;
  try {
    answers = answersOf(pattern, flags);
  } catch (e) {
    skipped++;
    if (process.env.SHOW) console.log(`/${pattern}/${flags}: ${e.message}`);
    continue;
  }
  if (process.env.SHOW) console.log(`/${pattern}/${flags}\n${answers[process.env.SHOW]}\n`);
  cases.push([pattern, flags, Object.fromEntries(Object.entries(answers).map(([name, text]) => [name, fnv(text)]))]);
}
if (!process.env.SHOW) {
  fs.writeFileSync(process.argv[2] ?? path.join(root, 'tests/regexp_cases.json'), `[\n${cases.map(c => JSON.stringify(c)).join(',\n')}\n]\n`);
  console.log(`${cases.length} patterns, ${skipped} left out (the library or the parser throws)`);
}
