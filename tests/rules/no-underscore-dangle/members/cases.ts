import _, { _named, other as _renamed } from './module';
import * as _namespace from './module';
const _a = 1, b_ = 2, __ = 3, _ = 4, ok_name = 5, __proto__ = 6;
let _late, $_ = 1;
var _twice = 1, _twice = 2;
declare const _declared: number;
declare function _declaredFunction(_x: number): void;
const [_first, second_, [_nested], ..._rest] = [1, 2, [3], 4] as any;
const { _key, key: _value, _default = 1, deep: { _inner, list: [_item] }, ..._others } = {} as any;
const { a = _a, ['x' + _a]: _computed } = {} as any;
const [{ _objectInArray }, _defaulted = 1] = [] as any;
for (const _i of [1]) _i;
for (let _j = 0, _k = 1; _j < _k; _j++);
for (const { _entry } in {}) _entry;
function _function(_param: number, param_ = 1, { _x }: any, [_y]: any, ..._z: any[]) {}
function _overload(a: string): void;
function _overload(a: any) {}
export default function _exported() {}
export function named_() {}
const f = function _expression(_param: any) {}, g = (_param: any, _with = 1, _optional?: any) => _param, h = async (..._all: any[]) => {};
class _Class<_T> {
	_field = 1;
	static _static = 2;
	#_private = 3;
	private_ = 4;
	declare _declared: number;
	accessor _accessor = 5;
	['_computed'] = 6;
	[_a] = 7;
	'_string' = 8;
	abstract_?: number;
	constructor(private _property: number, public readonly other_ = 1) {}
	_method(_p: any) { return this._field + this.#_private + this.constructor._static + super._method; }
	#_privateMethod() { return this.constructor?._static; }
	get _getter() { return 1; }
	set _setter(_v: number) {}
	static async *_generator() {}
	[_a]() {}
	_overloaded(a: string): void;
	_overloaded(a: any) {}
}
abstract class Abstract { abstract _method(_p: any): void; abstract _field: number; }
const object: any = { _property: 1, _method(_p: any) {}, get _getter() { return 1; }, [_a]() {}, '_string'() {}, _arrow: (_p: any) => _p, async *_generator() {}, _a };
object._member; object.member_; object?._optional; object['_literal']; object[_a]; object.a._b._c; object._called(); object.__proto__; object._; object.__;
object._assigned = object.nested_.x; delete object._deleted; (object as any)._cast; object!._nonNull;
class Derived extends _Class<any> { constructor() { super(1); super._method(1); this._field; this.constructor._a; (this)._field; this.a._b; new.target._x; this.constructor['constructor']._x; } }
interface _Interface { _property: number; _method(_p: any): void; new (_p: any): any; }
type _Type<_U> = { [_K in keyof _U]: _U[_K] } & ((_p: any) => void);
enum _Enum { _Member, Member_ }
namespace _Namespace { export const _inside = 1; }
_Namespace._inside; _Enum._Member;
_label: for (;;) break _label;
try {} catch (_error) { _error; }
using _resource = object; await using resource_ = object;
import.meta._env;
let x_: typeof object._member, \u005fescaped = 1, é_ = 2, _\u{61} = 3;
export { _a as _exportedName, _a as '_text' };
