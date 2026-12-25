declare const foo: string, value: unknown, n: number, é: string;
declare function f(value: unknown): void;
declare function wantsString(value: string): void;
declare function wantsTemplate(value: `${number}px`): void;
declare function wantsUnion(value: 'a' | 'b'): void;
declare function generic<T extends string>(value: T): T;
declare const A: any;

// Static interpolations
export const a = [`${'a'}`, `${"it's"}`, `${1}`, `${1.50}`, `${0xFF}`, `${1e21}`, `${true}`, `${null}`, `${1n}`, `${0xFFn}`, `${-1}`, `${+1}`, `${-0}`, `${-1n}`, `${-0n}`, `${-0x10n}`, `${`a`}`];
export const b = [`a${'b'}`, `${'a'}b`, `a${1}b${foo}`, `${foo}${'a'}`, `a${'`'}b`, `a${'${'}b`, `a${`b${1}`}`, `a${`\``}b`, `${'a'}${'b'}`, `${1}${2}`, `${''}`, `a${''}`];
export const dollars = [`$${'{a}'}`, `\$${'{a}'}`, `\\$${'{a}'}`, `${'$'}{a}`, `${foo}$${'{'}${foo}`];
export const nul = [`\0${1}`, `\0${'a'}`, `\\0${1}`, `${'\0'}1`, `a${'\0'}1${foo}`];
export const zero = [`a${'\0'}b`, `${'\0'}`, `a${'\0'}8`, `\0${8}${foo}`];
export const escapes = [`${'\n'}`, `\n${'a'}`, `a${'\n'}`, `${'é😀\u2028'}`, `${"\"'"}`, `a${"\"'"}`];
export const comments = [`${/* c */ 'a'}`, `a${'b' /* c */}`, `${foo /* c */}`, `${ 'a' }`, `a${ 1 }b`, `a${/* c */ foo}${'b'}`];
export const other = [`${/a/}`, `a${/a/}`, `${!1}`, `${-foo}`, `${+'1'}`, `${undefined}`, `a${foo}`, `${foo}a`, `${foo}${foo}`, `${foo}
`, `a`, ``];
export const wrapped = [`${'a' as string}`, `${('a')}`, `a${('b')}`, `${1!}`, `a${'b'}` as const, `${'a'}` as const];
export const tagged = [String.raw`${'a'}`, String.raw`${`${'a'}`}`];
export const lines = `a
${'b'}
`;

// A single expression
export const e1 = `${foo}`;
export const e2: string = `${n}`;
export const e3 = [`${value}`, `${n}`, `${(foo, foo)}`, `${(foo)}`, `${ foo }`, `${foo as string}`];
wantsString(`${n}`);
wantsTemplate(`${n}px`);
wantsUnion(`${foo as 'a'}`);
generic(`${foo}`);
f(`${foo}`);
f(`${foo}` as const);
f(<const>`${foo}`);
f(`${foo}` satisfies string);
export const literal: `${number}` = `${n}`;
export const typed: 'a' | 'b' = `${'a' as 'a' | 'b'}`;
export const any: any = `${n}`;
export const unknown: unknown = `${n}`;
export const record: Record<string, string> = { [`${n}`]: `${n}`, a: `${/* c */ n}` };
export const callee = [new (`${foo}` as any)(), new A[`${foo}`](), new (A[`${foo}`])(), `${foo}`.length, new `${foo}`.x()];
export const unicode = é + `${é}`;
export type T = `${'a'}` | `${string}` | `a${1}`;
export enum E { A = `${1}`, B = `a${'b'}` }
export async function* g(p = `${foo}`): AsyncGenerator<string> {
	if (foo) return`${foo}`;
	yield`${foo}`;
	await`${foo}`;
	typeof`${foo}`;
	void`${foo}`in {};
	for (const x of`${foo}`) f(x);
	throw`${foo}`;
}
`${'use strict'}`;
`a${'b'}`;
