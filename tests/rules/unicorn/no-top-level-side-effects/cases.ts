import {memo} from 'react';
declare const list: any[], key: string, local: any;
declare function init(value?: any): any;
export const exported = 1;

globalThis.a = 1;
(globalThis as any).a.b = 1;
window!.é ||= 2;
process.env.TZ = 'UTC';
undeclared.a = 1;
undeclared = 1;
name = 'a';
Array.prototype.at = init();
Array.prototype['a' + key] = init();
document.title++;
--document.a.b;
delete globalThis.a;
delete (globalThis as any)?.a.b;
void globalThis.a, typeof window, -globalThis.a;
[globalThis.a, local.b] = list;
({a: globalThis.a, ...window.b} = local);
[local.a, ...local.b] = list;
for (globalThis.a of list) globalThis.b = 1;
for (window.a in local) init();
for (const a of list) ;
local.a = 1;
local.a = globalThis.a = 1;
Object.assign(globalThis, {a: 1});
Object?.assign?.(globalThis, {a: 1});
Object['defineProperty'](Array.prototype, 'a', {});
Object[`freeze`](globalThis.a);
Object.freeze(local);
Object.freeze();
Object.keys(globalThis);
Object[key](globalThis);
(Object as any).seal(window);
Reflect.set(globalThis, 'a', 1);
Reflect.set(globalThis, 'a', 1, local);
Reflect.set(...list, 'a', globalThis);
Reflect.set(globalThis, ...list, 1);
Reflect.deleteProperty(window, 'a');
Reflect.assign(window, 'a');
globalThis.Object.assign(globalThis, {});
new Object.assign(globalThis, {});
init(globalThis.a = 1);

function f() { globalThis.a = 1; Object.assign(globalThis, {}); }
const arrow = (a = (globalThis.a = 1)) => globalThis.a = 1;
(() => { globalThis.a = 1; })();
class A {
	static a = (globalThis.a = 1);
	b = (globalThis.a = 1);
	static accessor c = (globalThis.a = 1);
	accessor d = (globalThis.a = 1);
	[(globalThis.e = 'e') as any] = 1;
	static { globalThis.a = 1; }
	static f = () => { globalThis.a = 1; };
	@(globalThis.a = init()) g() {}
	h(@init(globalThis.a = 1) a: any) {}
}
if (key) { globalThis.a = 1; } else { try { globalThis.a = 2; } catch { globalThis.a = 3; } }
{
	const window: any = {};
	window.a = 1;
	type process = 1;
	process.exitCode = 1;
}
namespace Space {
	globalThis.a = 1;
	const self: any = {};
	self.a = 1;
}
enum E { a = (globalThis.a = 1) }
export default (globalThis.a = memo(() => globalThis.b = 1));
