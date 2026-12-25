function declared() {}
function withThis() { return this; }
async function asynchronous() {}
function* generator() {}
const expression = function () {};
const named = function inner() { return inner; };
const arrow = () => {};
const block = () => { return 1; }, second = async () => {}, third = function* () {};
let later; later = function () {}; later = () => {};
var typed: () => void = () => {}, typedToo: () => void = function () {}, untyped = () => {};
const arrowWithThis = () => this;
const arrowWithDeepThis = () => { const nested = () => this; return nested; };
const arrowWithFunctionThis = () => function () { return this; };
const arrowWithParameterThis = (a = this) => a;
const functionWithThis = function () { return this; };
const { a = () => {}, b = function () {} } = {} as any, [c = () => {}] = [] as any;
const cast = (() => {}) as any, parenthesized = (() => {}), satisfied = (() => {}) satisfies any, call = (() => {})();
const object = { method() {}, arrow: () => {}, expression: function () {}, get a() { return () => {}; } };
class Class { field = () => {}; other = function () {}; method() { const inside = () => super.toString(); const outside = () => {}; const own = function () {}; function deep() {} return this; } static { const inStatic = () => this; const free = () => {}; } }
for (const item = () => {}; ; ) break;
for (const each of [() => {}]) { function inLoop() {} const inLoopToo = () => {}; }
export function exported() {}
export const exportedArrow = () => {}, exportedFunction = function () {}, exportedThis = () => this;
export const exportedTyped: () => void = () => {}, exportedTypedFunction: () => void = function () {};
export default function () {}
export { declared as other };
function overload(a: string): void;
function overload(a: number): void;
function overload(a: any) {}
export function exportedOverload(a: string): void;
export function exportedOverload(a: any) {}
function halfOverload(a: string): void;
export function halfOverload(a: any) {}
declare function ambient(): void;
declare function ambientToo(): void; function ambientToo() {}
export declare function exportedAmbient(): void;
switch (1 as number) { case 1: function inCase(a: string): void; case 2: function inCase(a: any) {} default: function inDefault() {} const arrowInCase = () => {}; }
{ function inBlock(a: string): void; function inBlock(a: any) {} function alone() {} }
if (1) { function inIf() {} } else { const inElse = () => {}; }
function outer() { function inner(a: string): void; function inner(a: any) {} function own() {} const inside = () => this; return () => this; }
namespace Space { function inNamespace(a: string): void; function inNamespace(a: any) {} export function exportedIn() {} export const arrowIn = () => {}; function overload() {} export function inBoth(a: string): void; export function inBoth(a: any) {} }
declare namespace Ambient { function a(): void; export function b(): void; }
const generic = <T,>(a: T) => a, withReturn = (): number => 1, guard = (a: any): a is string => true;
const nested = () => () => {}, nestedThis = () => { function f() { this; } const g = () => { this; }; };
using resource = (() => {}) as any;
