// Reported.
export const a1 = /a|b|c/;
export const a2 = /]|a|b/;
export const a3 = /-|a|c/;
export const a4 = /a|-|c/;
export const a5 = /(?:a|b|c)+/;
export const a6 = /(a|[b-d]|c|e)/;
export const a7 = /(?=a|b|c)/;
export const a8 = /(?<!a|b|c)/;
export const a9 = /(?<name>a|b|c)/;
export const a10 = /\s|\S|a/;
export const a11 = /\w|\d/;
export const a12 = /(?:\w|\d)+:/;
export const a13 = /(?:\w|\d|x)+:/;
export const a14 = /a|b|c|abc/;
export const a15 = /(?:b|c|d|abc|d|e)/;
export const a16 = /a|b|\w{3}|c|d/;
export const a17 = /^|a|b|c/;
export const a18 = /a|\b|b|c|d/;
export const a19 = /(?:^|a|b|c|.)$/;
export const a20 = /[a]|b/;
export const a21 = /[^a]|b|c/;
export const a22 = /[^a]|b|c/v;
export const a23 = /\^|a|b/;
export const a24 = /&|&|a/v;
export const a25 = /a|&&|&|b/;
export const a26 = /\W|\w/;
export const a27 = /.|\n|\r/;
export const a28 = /.|a|b/s;
export const a29 = /[\q{ab}]|a|b|c/v;
export const a30 = /a|b|c|[&&]/;
export const a31 = /[a&&b]|c|d/v;
export const a32 = new RegExp('a|b|c');
export const a33 = new RegExp('a|' + 'b|c');
export const a34 = new RegExp(
	'a|b' +
		'|c|d',
);
export const a38 = /(?:a|a)/;
export const a39 = /(?:a|b|a?|c|d|e)/;
export const a40 = /a|(?:b|c|d)|e/;
// The halves of a character, that are elements of their own without the `u` flag.
export const c1 = /[竈󠄀豆]|[煉󠄁獄]/;
export const c2 = /[👍]|a|[👎b]/;
// Not reported.
export const b1 = /a|b/;
export const b2 = /(?:a|b)c/;
export const b3 = /a|ab|b/;
export const b4 = /(?:)|a/;
