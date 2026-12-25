import json from './a.json' with {type: 'json'};
declare const foo: string;
declare function f(value: unknown): any;
declare const expect: (value: unknown) => {toMatchInlineSnapshot(value: string): void; toBe(value: string): void};

export const spaces = ['   ', '    ', '  ', ' ', '', "   ", `   `, `    `, ' a ', '  \t', '   a'];
export const escapes = ['\t\t\t', '\n\n\n', '\r\r\r', '\f\f\f', '\v\v\v', '\u00A0\u00A0\u00A0', '\uFEFF\uFEFF\uFEFF', '\u2028\u2028\u2028', '\u3000\u3000\u3000\u3000', '\u0020\x20 '];
export const others = ['aaa', '...', '\0\0\0', '\u200B\u200B\u200B', '\u0085\u0085\u0085', '\u180E\u180E\u180E', '\r\n\r\n', '\\n\\n'];
export const templates = [`

`, `



`, `		`, `			`, `\n\n\n`, `${foo}   `, `   ${foo}   `, String.raw`   `, foo`   `, `   ``a`];
export const calls = [f('   '), foo.split('   '), foo + '   ', '   ' + foo, '   '.length, `   `.length, f(('   ')), f(/* c */ '   ' /* c */)];
export const object = {'   ': '   ', ['   ']: 1, [`   `]: 1, a: {b: ['   ']}};
export const access = [(object as any)['   '], (object as any)?.[`   `]];
export const constant = '   ' as const;
export const constants = [{a: '   ', b: ['   '], c: f('   ')}, '   ', ...['   ']] as const;
export const satisfied = '   ' satisfies string;
export const nested = {a: '   ', b: [`   `], c: (() => '   ')()} satisfies object;
export const asserted = [<const>'   ', '   ' as string, <string>'   ', '   '!];
export type Spaces = '   ' | `   `;
export let typed: '   ' = '   ';
export enum Enum { a = '   ', '   ' = 1, b = `   ` }
export class Class {
	'   ' = '   ';
	['   ']: string = `   `;
	'    '() { return '   '; }
	static accessor '     ' = 1;
}
export interface Interface { '   ': '   ' }
export function keywords(value: string) {
	if (typeof'   ' === 'string') void'   ';
	for (const a of'   ') void a;
	for (const a in`   `) void a;
	switch (value) { case'   ': return'   '; case `    `: throw'   '; }
	const b = '   'in{};
	return b ? '   ' : `   `;
}
export function* generator() { yield'   '; yield`   `; }
export async function asynchronous() { await'   '; await import('   '); }
new ('   ' as any)();
new (f('   '))('   ');
new `   `.a();
new (`   `.a)();
new (class { a = '   ' })();
'   ';
('   ');
`   `;
expect(1).toMatchInlineSnapshot('   ');
expect(1).toMatchInlineSnapshot(`   `);
expect(1).toBe('   ');
void json;
export * as '   ' from './a';
export {foo as '    '};
export const prefix = "    ";
