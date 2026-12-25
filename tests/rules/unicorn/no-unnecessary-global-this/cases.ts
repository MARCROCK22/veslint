// unicorn/no-unnecessary-global-this

declare const anything: any;
declare function use(...values: any[]): any;
declare const declared: any;

globalThis.Array;
globalThis.Array.from([]);
globalThis.Array();
new globalThis.Array();
new globalThis.Map<string, number>();
globalThis.console.log(1);
globalThis.setTimeout(use);
globalThis.setTimeout!(use);
(globalThis.setTimeout as any)(use);
globalThis.String``;
globalThis.String.raw`a`;
(globalThis.String as any)``;
globalThis['Array'];
globalThis[`Array`];
globalThis['Arr' + 'ay'];
const key = 'Array';
globalThis[key];
globalThis[use()];
globalThis['a b'];
globalThis.missing;
globalThis.declared;
globalThis.document;
globalThis.window;
globalThis.self;
globalThis.name;
globalThis.undefined;
globalThis.NaN;
globalThis.Infinity;
globalThis.eval('1');
globalThis.eval;
use(globalThis.eval);
(globalThis.eval as any)('1');
globalThis.globalThis;
globalThis.globalThis.Array;
globalThis.this;
globalThis.class;
globalThis.arguments;
globalThis.Partial;
globalThis.HTMLElement;
globalThis.process;
globalThis!.Array;
(globalThis as any).Array;
(<any>globalThis).Array;
(globalThis).Array;
(globalThis satisfies any)['Array'];
anything.globalThis.Array;
class Derived extends globalThis.Array {}
const { a } = globalThis.Array as any;
const { Array: b } = globalThis;

// written
globalThis.Array = anything;
globalThis.Array ||= anything;
globalThis.name++;
delete globalThis.name;
delete (globalThis as any).name;
[globalThis.name] = anything;
({ a: globalThis.name } = anything);
({ a: globalThis.name = 1 } = anything);
({ ...globalThis.name } = anything);
for (globalThis.name of anything);
for (globalThis.name in anything);
(globalThis.name as any) = 1;
globalThis.console.log = use;

// optional
globalThis?.Array;
globalThis.Array?.from;
globalThis.Array?.from([]);
globalThis.setTimeout?.(use);
(globalThis.Array as any)?.from;
globalThis.Array!?.from;
globalThis?.Array.from;
use(globalThis.Array?.[1]);
globalThis.Array.from?.([]);

// existence
if (globalThis.Array) {}
if (!globalThis.Array) {}
if (globalThis.Array!) {}
if (use(globalThis.Array)) {}
if (globalThis.Array.from) {}
while (globalThis.Array) {}
do {} while (globalThis.Array);
for (; globalThis.Array;) {}
globalThis.Array ? 1 : 2;
1 ? globalThis.Array : globalThis.Map;
globalThis.Array && 1;
1 && globalThis.Array;
globalThis.Array || 1;
globalThis.Array ?? 1;
(globalThis.Array as any) ?? 1;
1 ?? globalThis.Array;
!!globalThis.Array;
Boolean(globalThis.Array);
globalThis.Array === undefined;
undefined !== globalThis.Array;
globalThis.Array == null;
globalThis.Array != (null as any);
(globalThis.Array as any) === undefined;
globalThis.Array === 'a';
globalThis.Array === void 0;
globalThis.Array > undefined;
typeof globalThis.Array;
typeof globalThis.Array === 'undefined';
'Array' in globalThis;

// comments and space
globalThis./* a */Array;
globalThis // a
	.Array;
/* a */ globalThis.Array /* b */;
typeof(globalThis).Array;
void(globalThis as any).Array;
use(1 in(globalThis as any).Array);
function returned() {
	if (use()) return(globalThis).Array;
	return globalThis.Array;
}
const object = { Array: globalThis.Array, [globalThis.String as any]: 1 };
use(...globalThis.Array as any);

// shadowed
function shadowed(Array: any, globalThis2: any) {
	globalThis.Array;
	globalThis.Map;
	{
		const Map = 1;
		globalThis.Map;
	}
}
function shadowed2(globalThis: any) {
	globalThis.Array;
}
{
	type Array = 1;
	globalThis.Array;
	interface Map {}
	globalThis.Map;
}
type Global = typeof globalThis.Array;
type Global2 = globalThis.Array<number>;
