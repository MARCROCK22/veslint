// Words.
export const a1 = /c|b|a/;
export const a2 = /(?:js|css|html)/;
export const a3 = /(foo|bar|baz)/;
export const a4 = /(?<name>foo|bar|baz)+$/;
export const a5 = /\b(?:while|do|for|if|else|foreach|return)\b/;
export const a6 = /\b(?:a|aa|ab|b)\b|x/;
export const a7 = /(?:C|b|a)/i;
export const a8 = /(?:b|B|a|A)\b/;
export const a9 = /\b(?:b|B|a|A)\b/i;
export const a10 = /(?:foo-bar|foo\+bar|foo\/bar|foo'|foo\?|foo)\b/;
export const a11 = /\b(?:foo bar|foo|bar)\b/;
export const a12 = /\b(?:b[ab]|ba|aa?|a{2,3}b|[ab]c)\b/;
export const a13 = /\b(?:b(?=\w)a|a(?!b)c|aa)\b/;
export const a14 = /\b(?:[c-e]x|c|b+|b)\b/;
export const a15 = /\b(?:(?:c|b)a|a)\b/;
export const a16 = /\b(?:(c)|b|a)\b/;
export const a17 = /\b(?:(?:z|y)?b|a|x)\b/;
export const a18 = /\b(?:c|(?:)b|a)\b/;
export const a19 = /\b(?:\x62|a|ab)\b/;
export const a20 = /(?:b|a|\d|d|c|e|bb)\b/;
export const a21 = /\b(?:é|b|a)\b/;
export const a22 = /\b(?:ſ|k|K|S|s)\b/iu;
// Numbers.
export const b1 = /\b(?:10|9|2|1|100)\b/;
export const b2 = /\b(?:1|10|2|a|20|3)\b/;
export const b3 = /\b(?:0|10|01|2)\b/;
export const b4 = /1|10|2/;
export const b5 = /\b(?:12|3|5a|40|5)\b/;
export const b6 = /(?:2|1)$/;
export const b7 = /\b(?:99999999999999999999|3|2)\b/;
// Runs of at least three.
export const c1 = /\b(?:\s|c|b|a|\d|b|a)\b/;
export const c2 = /\b(?:c+|b|a|aa|\W)\b/;
export const c3 = /\b(?:c|b|\W|a)\b/;
// Strings of a class.
export const d1 = /[\q{red|green|blue}]/v;
export const d2 = /[\q{10|9|1|a}]/v;
export const d3 = /[\q{b|a}--\q{a}]/v;
export const d4 = /[\q{|a}\q{Ab|aB|ab}]/vi;
export const d5 = /(?:[\q{bc|a}]b|aa|[\q{ab|a}])\b/v;
RegExp('(?:c|' + 'b|a)');
RegExp('(?:c|b|a)');
// Not reported.
export const e1 = /a|b|c/;
export const e2 = /(?:ab|a|abc)/;
export const e3 = /(?:b|a(?:a))/;
export const e4 = /(?=c|b|a)/;
export const e5 = /(?:\+|-|\*)/;
export const e6 = /(?:a|b)/;
export const e7 = /\w|a/;
export const e8 = /[\q{a|b}]/v;
