class Simple {
	_field = 1;
	_method() { return this._field; }
	get _value() { return this._method(); }
	set _value(value) { this._field = value; }
	accessor _accessor = 1;
	use() { return [this._value, (this as any)._field, this!._method(), this._accessor, () => this._field++]; }
}
class Modifiers {
	private _a = 1;
	declare _b: string;
	readonly _c = 1;
	static _d = 1;
	@dec _e = 1;
	_ = 1;
	__double = 1;
	_1digit = 1;
	_constructor = 1;
	['_computed'] = 1;
	'_quoted' = 1;
	_optional?: string;
	_typed: string = '';
	use() { return [Modifiers._d, this.__double, this._typed, this._optional]; }
}
class HasPrivate { #taken = 1; _taken = 2; }
class Duplicate { _twice = 1; _twice = 2; use() { return this._twice; } }
class Overloads { _over(a: string): void; _over(a: number): void; _over(a: any) {} }
class External { _external = 1; use(other: External) { return other._external; } }
class Optional { _optional = 1; use() { return this?._optional; } }
class Deleted { _deleted = 1; use() { delete (this as any)._deleted; } }
class Bracket { _bracket = 1; use() { return this['_bracket']; } }
class Destructured { _destructured = 1; use() { const {_destructured} = this; return _destructured; } }
class Initializer { before = this._later; _later = 1; after = this._later; arrow = () => this._later; }
class SelfInitializer { _self = () => this._self; }
class Static { static _count = 1; static next() { return this._count++; } _instance = 1; static { this._instance; } }
class Observed { _observed = 1; use() { return {...this}; } }
class ObservedKeys { _keys = 1; use() { return Object.keys(this as any); } }
class ObservedJson { _json = 1; use() { return JSON.stringify(this); } }
class ObservedRest { _rest = 1; use() { const {...rest} = this; return rest; } }
class NotObserved { _fine = 1; use() { return Reflect.ownKeys(this) && Object.is(this, 1) && other.keys(this); } }
class Base { _inherited = 1; }
class Derived extends Base { _inherited = 2; use() { return this._inherited; } }
class OwnName { _shared = 1; use() { return this._shared; } }
class OwnNameToo { _shared = 1; use() { return this._shared; } }
class Outer { _outer = 1; use() { return class { _innerOnly = 1; m() { return this._outer; } }; } }
class Rebound { _rebound = 1; use() { return function (this: any) { return this._rebound; }; } }
class Key { _key = 1; [this._key] = 2; }
class Bound {
	constructor() {
		this._handle = this._handle.bind(this);
		this.ready = true;
	}
	_handle(event: Event): void { console.log(event, this.ready); }
	use() { addEventListener('click', this._handle); }
	ready = false;
}
class BoundAsync {
	constructor() { this._load = this._load.bind(this) }
	async _load() { await 1; }
}
class BoundNext {
	constructor() {
		const a = 1
		this._load = this._load.bind(this);
		[a].map(String);
	}
	_load() {}
}
class BoundArguments { constructor() { this._load = this._load.bind(this); } _load() { return arguments; } }
class BoundGeneric { constructor() { this._load = this._load.bind(this); } _load<T>(a: T) { return a; } }
class BoundGenerator { constructor() { this._load = this._load.bind(this); } * _load() {} }
class BoundThis { constructor() { this._load = this._load.bind(this); } _load(this: BoundThis) {} }
class BoundTwice { constructor() { this._load = this._load.bind(this); this._load = this._load.bind(this); } _load() {} }
class BoundComment { constructor() { this._load = this._load.bind(this /* why */); } _load() {} }
class BoundCommentSignature { constructor() { this._load = this._load.bind(this); } _load /* why */ () {} }
class BoundElsewhere { init() { this._load = this._load.bind(this); } _load() {} }
class Written { use() { this._write = () => {}; } _write() {} }
declare function dec(...values: any[]): any;
declare const other: any;
