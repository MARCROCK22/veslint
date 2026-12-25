// unicorn/no-using-resource-escape

declare function open(): Disposable & { value: number };
declare function openAsync(): AsyncDisposable;
declare function use(...values: unknown[]): any;
declare function decorate(...values: unknown[]): any;
declare const anything: any;

function returned() { using file = open(); return file; }
async function returnedAsync() { await using file = openAsync(); return file; }
function several() {
	using a = open(), b = open();
	using c = open();
	const d = open();
	if (anything) return [a, b, a];
	if (anything) return { a, b: b, c: [c], ...a, [use(a)]: 1, d };
	if (anything) return { a() { return a; }, get b() { return b; }, c: () => c };
	if (anything) return [...a as any, , b];
	if (anything) return a ? a : b;
	if (anything) return a ? b : a;
	if (anything) return a ? b : [a, c];
	if (anything) return d ? a : b;
	if (anything) return (a as any) ? c : a;
	if (anything) return a && b;
	if (anything) return a || b;
	if (anything) return a ?? b;
	if (anything) return (a, b);
	if (anything) return (b, 1);
	if (anything) return a as any;
	if (anything) return a!;
	if (anything) return <any>a;
	if (anything) return a satisfies Disposable;
	if (anything) return (a);
	if (anything) return a.value;
	if (anything) return a?.value;
	if (anything) return use(a);
	if (anything) return new Map([[a, b]]);
	if (anything) return `${a}`;
	if (anything) return !a;
	if (anything) return a = b;
	if (anything) return class { a = a; };
	if (anything) return d;
	if (anything) return () => d;
	return;
}
function functions() {
	using file = open();
	using other = open();
	const arrow = () => file.value;
	const expression = function () { return file; };
	const both = () => use(file, other);
	const nested = () => () => file;
	const wrapped = (() => file) as any;
	const aliased = arrow;
	let replaced = () => file;
	const { destructured } = { destructured: () => file };
	const shadowed = (file: any) => file;
	const typed = () => { let x: typeof file; };
	const typed2 = (value: typeof file) => value;
	const named = function file() { return file; };
	const evaluated = () => eval('file');
	function declared() { use(file); }
	function written() { use(file); }
	written = anything;
	function unused() {}
	async function* generator() { yield file; }
	if (anything) return arrow;
	if (anything) return expression;
	if (anything) return both;
	if (anything) return nested;
	if (anything) return wrapped;
	if (anything) return aliased;
	if (anything) return replaced;
	if (anything) return destructured;
	if (anything) return shadowed;
	if (anything) return typed;
	if (anything) return typed2;
	if (anything) return named;
	if (anything) return evaluated;
	if (anything) return declared;
	if (anything) return written;
	if (anything) return unused;
	if (anything) return generator;
	if (anything) return [arrow, declared, both];
	if (anything) return () => file;
	if (anything) return function () { return () => use(file, other); };
	if (anything) return () => { const file = 1; return file; };
	if (anything) return () => arrow();
	if (anything) return { arrow };
	return function inner() { return file; };
}
function keys() {
	using file = open();
	const key = 'a';
	if (anything) return () => { interface A { [file.value]: 1 } };
	if (anything) return () => { abstract class A { abstract [file as any](): void; } };
	if (anything) return () => { abstract class A { abstract [file as any]: number; } };
	if (anything) return () => { abstract class A { abstract accessor [file as any]: number; } };
	if (anything) return () => { class A { declare [file as any]: number; } };
	if (anything) return () => { class A { [file as any]: number = 1; } };
	if (anything) return () => { class A { [file as any]() {} } };
	if (anything) return () => { class A { static a = file; } };
	if (anything) return () => { class A { @decorate(file) a = 1; } };
	if (anything) return () => { type A = typeof file; };
	if (anything) return () => { type A = typeof file.value; };
	return key;
}
function owners() {
	using file = open();
	const inner = () => { return file; };
	const inner2 = () => { using file = open(); return file; };
	{
		using block = open();
		return block;
	}
	for (using loop of [open()]) { return loop; }
	for (using loop = open(); ;) { return loop; }
	try { return file; } finally { use(1); }
}
function types() {
	using file = open();
	type file = number;
	{
		type file = string;
		return file;
	}
}
class Holder {
	get() { using file = open(); return file; }
	constructor() { using file = open(); return file as any; }
	static { using file = open(); use(file); }
}
const arrowBody = () => { using file = open(); return file; };

using exported = open();
await using exportedAsync = openAsync();
using a = open(), b = open();
const held = { exported };
const captured = () => exported;
function capturing() { return exported; }
export { exported };
export { exported as renamed, exportedAsync, a as b2 };
export { type exported as typeOnly };
export type { exported as typeOnly2 };
export { held, captured, capturing };
export { a as 'string name' };
export const constant = exported;
export const constant2 = [a, b], constant3 = b;
export const { value } = exported;
export let changing = exported;
export var old = exported;
export function declared() { return exported; }
export async function declaredAsync() { return a; }
export class Exported { a = a; }
export enum Kind { A }
export { missing };
export { x } from './x';
export * from './x';
export default exported;
namespace Space {
	using inside = open();
	export const kept = inside;
	export { inside };
}
