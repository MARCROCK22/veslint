declare const foo: string, é: string, $a: string;
export const a = [`{foo}`, `a {foo} b`, `$foo}`, `a $foo} b`, `{foo.bar.baz}`, `$foo.bar}`, `{$foo}`, `{_a1}`, `{foo}{bar}`, `$foo}$bar}`];
export const none = [`{{foo}}`, `{foo}}`, `{{foo}`, `\{foo}`, `\\{foo}`, `$\{foo}`, `\u{61}`, `{ foo }`, `{foo.}`, `{.foo}`, `{1a}`, `{}`, `{é}`, `{foo-bar}`, `{foo()}`, `{foo[0]}`, `$foo`, `\$foo}`, `$foo}}`, `{$foo}}`, `$}`, `foo}`];
export const overlap = [`{a$b}`, `$a$b}`, `{a.b$c}`, `$$foo}`, `{$$}`, `$a.$b}`];
export const mixed = [`${foo} {foo} $foo}`, `${foo}{foo}`, `$${foo}}`, `{${foo}}`, `${`{foo}`}{bar}`, `é😀 {foo}`, `${é}😀$foo}`];
export const reserved = [`{if}`, `{this}`, `{this.a}`, `{null}`, `{true}`, `{false}`, `{eval}`, `{undefined}`, `{NaN}`, `{globalThis}`, `{Infinity}`, `{class}`, `{class.a}`, `{await}`, `{let}`, `{static}`, `{async}`, `{of}`, `{type}`, `$if}`, `{enum}`, `{package.a}`];
export const special = [`{import}`, `{import.meta}`, `{import.meta.url}`, `{import.a}`, `{new}`, `{new.target}`, `{super}`, `{super.a}`, `{arguments}`, `{arguments.length}`, `$import.meta}`];
export function f() {
	const g = () => `{new.target} {super.a} {arguments} {new.a}`;
	return [`{new.target}`, `{super.a}`, `{arguments}`, `{super}`, g];
}
export class C {
	a = `{new.target} {super.a} {arguments} {super}`;
	accessor b = `{new.target} {super.a} {arguments}`;
	static c = () => `{new.target} {super.a} {arguments}`;
	static { f(); void `{new.target} {super.a} {arguments}`; }
	[`{new.target} {arguments}`]() { return `{new.target} {super.a} {arguments}`; }
	get d() { return `{super.a}`; }
	constructor() { void `{super.a}`; }
	e = function () { return `{new.target} {super.a} {arguments}`; };
}
export const object = {
	a() { return `{super.a} {new.target}`; },
	get b() { return `{super.a}`; },
	set b(value) { void `{super.a}`; },
	c: function () { return `{super.a} {new.target}`; },
	d: () => `{super.a} {new.target}`,
	[`{super.a}`]: 1,
};
export const declarations = `import {foo} from 'a';
	export {foo};
const {foo} = bar; const {foo} = bar;
let {foo}, {bar} = 1;
var a, {foo};
const a = {foo};
constant {foo} import_ {foo}
importer {foo}
 import type {foo} from 'a';
{foo} import {foo}
import $foo}`;
export const binding = `${foo} import {foo}`;
export const firstLine = `import {foo}`;
export const comments = `/* {foo} $foo} */ {foo} /** @param {string} a */
/* ${foo} {foo} */ {foo} /*/ {foo} */ {foo}
/* {foo}`;
export const commentAcross = `/* ${'*/'} {foo} */ {foo}`;
export const tagged = [String.raw`{foo}`, String.raw`${`{foo}`}`];
export type T = `{foo}` | `$foo}`;
export const typed = [`{foo}` as string, (`{foo}`)!, `{foo}` satisfies string];
export const text = '{foo}';
export enum E { A = `{foo}` }
