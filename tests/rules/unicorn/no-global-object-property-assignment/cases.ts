export {};
declare const value: any, key: string, object: any, list: any[];
const constant = 'known';
let changing = 'a';

globalThis.a = 1;
window.a += 1;
self['a'] ||= 1;
global.a++;
--globalThis.a;
(globalThis as any).a = 1;
(<any>window).a = 1;
globalThis!.a! = 1;
(globalThis.a as any) = 1;
(((globalThis.a satisfies any))) = 1;
globalThis[key] = 1;
globalThis[constant] = 1;
globalThis[changing] = 1;
globalThis['a' + 'b'] = 1;
globalThis[`a${constant}`] = 1;
globalThis[1] = 1;
globalThis[Symbol.iterator] = 1;
globalThis.a.b = 1;
globalThis.window.a = 1;
globalThis.a, (globalThis).é = 1;
delete globalThis.a;
delete (window as any).a;
delete globalThis.a.b;
({a: globalThis.a, ...window.b} = object);
({a: globalThis.a = 1, [globalThis.k]: self.c} = object);
[globalThis.a, , [window.b], ...self.c] = list;
[globalThis.a = globalThis.b] = list;
for (globalThis.a of list) globalThis.b;
for ((window as any).a in object) ;
frames.a = 1;
globalThis = value;
void globalThis.a, typeof window.a;
globalThis.a();
new globalThis.A();
globalThis.a = window.b = self.c;
function shadowed(window: any) {
	window.a = 1;
	self.a = 1;
	{
		const self: any = {};
		self.a = 1;
	}
}
{
	type globalThis = string;
	interface self {}
	globalThis.a = 1;
	self.a = 1;
}
class A {
	static {
		globalThis.a = 1;
	}
	a = window.a = 1;
	#p = 1;
}
