class Base {
	get both() { return 1; }
	set both(value) {}
	get getter() { return 1; }
	set setter(value: number) {}
	accessor automatic = 1;
	method() {}
	field = 1;
	static get both() { return 1; }
	static set both(value) {}
	get 'quoted name'() { return 1; }
	set 'quoted name'(value) {}
	get 1() { return 1; }
	set 1(value) {}
	get [`template`]() { return 1; }
	set [`template`](value) {}
	get [Symbol.iterator]() { return 1; }
	set [Symbol.iterator](value) {}
	get constructor() { return 1 as never; }
	set constructor(value) {}
	get #secret() { return 1; }
	set #secret(value) {}
}
class Getter extends Base {
	get both() { return 1; }
	set getter(value: number) {}
	get setter() { return 1; }
	get automatic() { return 1; }
	set method(value: any) {}
	get field() { return 1; }
	static get both() { return 1; }
	set ['quoted' + ' name'](value: number) {}
	get 1.0() { return 1; }
	get template() { return 1; }
	get [Symbol.iterator]() { return 1; }
	get constructor() { return 1 as never; }
	set #secret(value: number) {}
}
class Complete extends Base {
	get both() { return 1; }
	set both(value) {}
	set both(value) {}
}
class Static extends Base { static get both() { return 1; } static get name() { return ''; } static set length(value: number) {} }
class Through extends Complete { get both() { return 1; } }
class Middle extends Base { both = 1 as never; }
class AfterMiddle extends Middle { get both() { return 1 as never; } }
class DeclaredMiddle extends Base { declare both: number; }
class AfterDeclared extends DeclaredMiddle { get both() { return 1; } }
const alias = Base;
const alias2 = alias;
class Aliased extends alias2 { set both(value) {} }
let mutable = Base;
class Mutable extends mutable { set both(value) {} }
const Expression = class { get x() { return 1; } set x(value) {} };
class FromExpression extends Expression { get x() { return 1; } }
class Inline extends (class { get x() { return 1; } set x(value) {} }) { set x(value) {} }
class Unknown { get [Math.random()]() { return 1; } get x() { return 1; } set x(value) {} }
class FromUnknown extends Unknown { get x() { return 1; } }
class Cast extends (Base as any) { get both() { return 1; } }
class Self extends Self { get both() { return 1; } }
@dec class DecoratedClass extends Base { get both() { return 1; } }
class DecoratedMember extends Base { @dec get both() { return 1; } }
class DecoratedBase { @dec get x() { return 1; } set x(value) {} }
class FromDecorated extends DecoratedBase { get x() { return 1; } }
abstract class Abstract { abstract get x(): number; abstract set x(value: number); }
class FromAbstract extends Abstract { get x() { return 1; } }
declare class Ambient { get x(): number; set x(value: number); }
class FromAmbient extends Ambient { get x() { return 1; } }
declare function dec(...values: any[]): any;
