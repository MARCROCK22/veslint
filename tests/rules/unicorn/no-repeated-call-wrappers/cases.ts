/* Comments and Unicode: ñ 😀 */
export {};
function twice() { return 1; }
String(twice()); String(/* ñ */ twice());
const arrow = () => 'a';
new Set(arrow()); new Set(arrow());
const typed = (function () { return [1]; }) as () => number[];
new Set<number>(typed()); new Set<number>(typed());
const mixed = () => [1];
new Set<number>(mixed()); new Set<string | number>(mixed());
const differs = () => 1;
String(differs()); Number(differs());
async function later() { return 1; }
String(later()); String(later());
function* generated() { yield 1; }
new Set(generated()); new Set(generated());
function once() { return 1; }
Boolean(once());
function recursive(n: number): string { return n ? String(recursive(n - 1)) : ''; }
String(recursive(1)); String(recursive(2));
const optional = () => 1;
String(optional?.()); String(optional?.());
const asserted = () => 1;
String(asserted()!); String(asserted()!);
const callee = () => 1;
String((callee as () => number)()); String(callee!());
function shadow() { return 1; }
{ const String = (value: number) => value; String(shadow()); }
String(shadow());
class Box { #size() { return 1; } static make() { return 2; } width() { return Number(this.#size()) + Number(this.#size()); } }
String(Box.make()); String(Box.make());
const object = { method() { return 1; } };
BigInt(object.method()); BigInt(object.method());
export function exported() { return 1; }
String(exported()); String(exported());
let reassigned = () => 1;
reassigned = () => 2;
String(reassigned()); String(reassigned());
const passed = () => 1;
[1].map(passed); String(passed()); String(passed());
const 名前 = () => 1; String(名前()); String(名前());
