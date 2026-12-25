// Generates tests/regexp_search_cases.json for jsregexp/regexp_run_test.v: what
// `new RegExp(pattern, flags).exec(text)` gives in the Node that runs this script (V8), for the
// patterns below and for random ones: the index of the match and its captures.
//
//   node tools/gen_regexp_search_cases.mjs [RANDOM PATTERNS] [SEED]
import fs from 'node:fs';
import path from 'node:path';

const count = Number(process.argv[2] ?? 1500);
let seed = Number(process.argv[3] ?? 1);
const random = (n) => {
	seed = (Math.imul(seed, 1103515245) + 12345) >>> 0;
	return (seed >>> 8) % n;
};
const pick = (list) => list[random(list.length)];

// A search that only a memory of what has failed makes short: V8 needs too long, and the answers
// are the ones of shorter texts.
const long = [
	['^(a+)+$', '', `${'a'.repeat(40)}b`, null],
	['^(a|aa)+$', '', `${'a'.repeat(60)}b`, null],
	['(x+x+)+y', '', 'x'.repeat(40), null],
	['^(([a-z])+.)+[A-Z]([a-z])+$', '', 'a'.repeat(50), null],
	['^(?:(?:a?)*b?)*c$', 'u', 'ab'.repeat(30), null],
	['a*a*a*a*a*a*b', '', 'a'.repeat(300), null],
	['^(?:a{1,40}){1,40}b$', '', `${'a'.repeat(60)}c`, null],
	['(?=(a+)+$)b|(?!(a+)+c)a', '', `${'a'.repeat(40)}b`, [0, 'a', null, null]],
	['^(?:.*,){12}P', '', '1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24', null],
];

const written = [
	['(a??){3}b', '', ['aab', 'b', 'aaab']], ['(?:a??){2,3}?(a*)', '', ['aaaa', '']], ['(z)((a+)?(b+)?(c))*', '', ['zaacbbbcac']],
	['(?:(a)|b)*', '', ['ab', 'ba', 'aab']], ['(?:(a)|(b)|(c)){2,}', '', ['abc', 'cab', 'a']], ['(a*)*', '', ['b', 'aa']], ['(?=(a+))a*b\\1', '', ['baaabac']],
	['(.*?)a(?!(a+)b\\2c)\\2(.*)', '', ['baaabaac']], ['(?<=(\\d+)(\\d+))$', '', ['1053']], ['(?<=\\1(\\d+))x', '', ['1212x', '12x']], ['(?<!ab{2,4})c', '', ['abbc', 'abc', 'c']],
	['(?:ab){0,60}c', '', [`${'ab'.repeat(60)}c`, `${'ab'.repeat(61)}c`, 'c']], ['^(?:(a)|b){55}$', '', ['ab'.repeat(27) + 'a', 'ab'.repeat(27) + 'b', 'a'.repeat(54)]],
	['^(?:a?b??){100,}?c', '', ['c', 'abababc']], ['(?:(a|b)(?=c)|(c)){1,90}', '', ['acbcac']], ['^(?:(?:ab?){2,40}c){2,40}$', '', ['abacaabc', 'aac', 'abababcabac'.repeat(3)]],
	['(ſ)\\1', 'i', ['ſs', 'ſſ', 'ſS']], ['(ſ)\\1', 'iu', ['ſs', 'ſſ', 'ſS']], ['(k)\\1', 'i', ['kK', 'k\u212a']], ['(k)\\1', 'iu', ['kK', 'k\u212a']], ['(ß)\\1', 'i', ['ßẞ', 'ßß']], ['(ß)\\1', 'iu', ['ßẞ', 'ßß']],
	['(é|σ)\\1', 'i', ['éÉ', 'σς', 'σΣ', 'Σς']], ['(?<n>a)\\k<n>', 'i', ['aA', 'ab']], ['(?i:(a)\\1)b', '', ['aAb', 'aAB', 'Aab']], ['(?<\\u0061b>x)\\k<a\\u{62}>', 'u', ['xx', 'xy']],
	['(?<\\u{1d4d0}>x)\\k<𝓐>', '', ['xx', 'xy']], ['(?:(?<n>a)|(?<n>b))\\k<n>', '', ['aa', 'bb', 'ab']], ['.', 'u', ['😀']], ['^.$', '', ['😀']], ['^..$', '', ['😀']], ['^.$', 's', ['\n']], ['^b', 'm', ['a\nb']],
	['^\\p{RGI_Emoji}', 'v', ['👨‍👩‍👧‍👦a', '👍🏽', '👍', '🇪🇸', '1️⃣', '1', '🏴󠁧󠁢󠁥󠁮󠁧󠁿', '⌚', '©', '©️', 'ab']], ['[\\p{RGI_Emoji}--\\p{RGI_Emoji_Flag_Sequence}--👍]+', 'v', ['🇪🇸👍👍🏽😀']],
	['^[\\p{Emoji_Keycap_Sequence}\\p{Basic_Emoji}a]{2,3}$', 'v', ['1️⃣😀a', '1️⃣', 'aa']], ['[\\p{RGI_Emoji_ZWJ_Sequence}&&\\q{👩‍💻|a}]', 'v', ['x👩‍💻', 'a']], ['\\p{Basic_Emoji}', 'iv', ['Ⓜ️', 'ⓜ️', 'ⓜ']],
	['\\p{RGI_Emoji_Modifier_Sequence}(?<=(\\p{RGI_Emoji_Tag_Sequence})?.)', 'v', ['👍🏿']],
];

const atoms = ['a', 'b', 'c', '.', '[ab]', '[^a]', '\\w', '\\b', '\\B', '^', '$', '(?:)', '[^]', 'a', 'b', 'ab', 'é'];
const quantifiers = ['*', '+', '?', '*?', '+?', '??', '{2}', '{1,2}', '{0,3}?', '{2,}', '{0}', '{3,30}', '{2,60}?'];
let groups;
const node = (depth) => {
	const kind = random(depth > 3 ? 4 : 13);
	if (kind < 5) return pick(atoms);
	if (kind < 7) return `${node(depth + 1)}${node(depth + 1)}`;
	if (kind === 7) return `(?:${node(depth + 1)}|${node(depth + 1)})`;
	if (kind === 8) {
		groups++;
		return `(${node(depth + 1)})`;
	}
	if (kind === 9 || kind === 10) return `(?:${node(depth + 1)})${pick(quantifiers)}`;
	if (kind === 11) return `(?${pick(['=', '!', '<=', '<!'])}${node(depth + 1)})`;
	return groups ? `(?:\\${1 + random(groups)})${pick(['', '', '*', '?'])}` : pick(atoms);
};
const cases = [];
const add = (pattern, flags, text) => {
	const match = new RegExp(pattern, flags).exec(text);
	cases.push([pattern, flags, text, match && [match.index, ...Array.from(match, (part) => part ?? null)]]);
};
for (const [pattern, flags, texts] of written) for (const text of texts) add(pattern, flags, text);
for (let i = 0; i < count; i++) {
	groups = 0;
	const pattern = node(0) + node(0);
	const flags = pick(['', '', 'i', 'u', 'm', 's', 'iv']);
	for (let k = 0; k < 3; k++) {
		let text = '';
		for (let n = random(9); n > 0; n--) text += pick(['a', 'b', 'c', 'a', 'b', 'A', 'é', '\n', ' ']);
		add(pattern, flags, text);
	}
}
const file = path.resolve(import.meta.dirname, '../tests/regexp_search_cases.json');
fs.writeFileSync(file, `[\n${[...long, ...cases].map((entry) => JSON.stringify(entry)).join(',\n')}\n]\n`);
console.log(`${long.length + cases.length} cases`);
