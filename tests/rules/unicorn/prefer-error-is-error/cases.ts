export {};
declare const value: unknown, other: any, name: string;
declare function get(): any;

value instanceof Error;
if (!(value instanceof Error)) get();
(get(), value) instanceof Error;
(value as any) instanceof Error;
<any>value instanceof Error;
value! instanceof (Error);
value instanceof (Error as any);
value instanceof globalThis.Error;
value /* kept */ instanceof Error;
(/* inside */ value) instanceof Error;
other.a?.b instanceof Error === true;
(await get()) instanceof Error;
({}) instanceof Error;
(function () {}) instanceof Error;

Object.prototype.toString.call(value) === '[object Error]';
Object.prototype.toString.call(value) !== `[object Error]`;
'[object Error]' == Object.prototype.toString.call(other.a);
"[object Error]" != ({}).toString.call((get(), value));
({}).toString.call(value) === '[object Error]';
({a: 1}).toString.call(value) === '[object Error]';
Object.prototype.toString.call(value)! === '[object Error]';
(Object.prototype.toString.call(value)) === ('[object Error]');
Object.prototype.toString.call(value) === ('[object Error]' as string);
Object?.prototype.toString.call(value) === '[object Error]';
Object.prototype.toString.call?.(value) === '[object Error]';
Object.prototype.toString.call(...get()) === '[object Error]';
Object.prototype.toString.call(value, ) === '[object Error]';
Object.prototype.toString.call(value) > '[object Error]';
Object.prototype.toString.call(value /* gone */) === '[object Error]';
Object.prototype.toString.call(value) === '[object Error]' && value instanceof Error;
'[object Error]' === '[object Error]';

function* spaces(v: any) {
	yield(v) instanceof Error;
	if (v) return(v) instanceof Error;
	yield'[object Error]' === Object.prototype.toString.call(v);
	typeof(v instanceof Error);
	return'[object Error]' !== Object.prototype.toString.call(v);
}
const arrow = (v: any) => (v) instanceof Error;
const conditional = value instanceof Error ? 'é' : value instanceof Error;

function shadowed(Error: any) {
	return value instanceof Error || Object.prototype.toString.call(value) === '[object Error]';
}
function shadowedObject(Object: any) {
	return value instanceof Error || Object.prototype.toString.call(value) === '[object Error]';
}
{
	type Error = string;
	interface Object {}
	value instanceof Error;
	Object.prototype.toString.call(value) === '[object Error]';
}
{
	enum Error { a }
	value instanceof Error;
}
namespace Inner {
	class Error {}
	value instanceof Error;
}
