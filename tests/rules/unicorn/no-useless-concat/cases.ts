declare const foo: string, bar: () => string, é: string;
declare function f(value: unknown): void;
export const a = ['a' + 'b', "a" + 'b', 'a' + "b'c", `a` + 'b', `a` + `b`, 'a' + ``, '' + ''];
export const chain = ['a' + 'b' + 'c', foo + 'a' + 'b', foo + 'a' + 'b' + 'c', 'a' + foo + 'b', 'a' + (foo + 'b')];
export const parens = [(foo + 'a') + 'b', foo + ('a') + ('b'), ('a') + ('b'), (('a') + 'b'), ('a' + 'b') + 'c', 'a' + ('b' + 'c')];
export const templates = [`${foo}` + 'b', 'a' + `${foo}`, `a${foo}` + `b${foo}`, foo + `a${foo}` + 'b', foo + 'a' + `b${foo}`];
export const raw = ['a\n`${' + `${foo}`, '\0' + `${foo}`, `${foo}` + 'a\\`b', `${foo}` + '\${a}'];
export const curly = ['$' + '{foo}', '$' + '{}', '${' + 'foo}', '$' + `{${foo}}`, `${foo}$` + '{a}', `${foo}\$` + '{a}', '$' + '{foo', '${}' + '${a}'];
export const comments = ['a' /* c */ + 'b', 'a' + /* c */ 'b', 'a' + 'b' /* c */, /* c */ 'a' + 'b', foo /* c */ + 'a' + 'b', ('a' /* c */) + 'b'];
export const lines = ['a' +
	'b', 'a'
	+ 'b', `a
b` + 'c', 'a' + `b
c`, foo +
	'a' + 'b'];
export const wrapped = ['a' as string + 'b', ('a' as string) + 'b', ('a' + 'b') as string, ('a' + 'b')!, <string>('a' + 'b')];
export const other = ['a' - 'b' as never, 1 + 'a', 'a' + 1, 'é😀' + '\u2028\t', String.raw`a` + 'b', 'a' + String.raw`b`];
export const unicode = [é + 'a' + 'b', 'é' + 'b'];
export type X = 'a';
export enum E { A = 'a' + 'b', B = `a` + `b` }

'use' + ' strict';
('use' + ' strict');
'a' + 'b' as string;
`a` + `b`;
foo
'a' + 'b'
foo
`${foo}` + 'b'
foo
;`${foo}` + 'b'
function g() {
	'use' + ' strict';
	return`${foo}` + 'b';
}
function* h() {
	yield`a${foo}` + 'b';
	typeof`${foo}` + 'b';
	if (foo) 'a' + 'b';
	{ 'a' + 'b'; }
	f(foo in {} ? 'a' + 'b' : 'c' + 'd');
}
export class C { ['a' + 'b'] = 'c' + 'd'; static { 'a' + 'b'; } }
export { g, h, bar };
