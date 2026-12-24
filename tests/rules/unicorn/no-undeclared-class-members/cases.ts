class Foo {
	declared = 1;
	'quoted' = 1;
	['computed'] = 1;
	#secret = 1;
	static other = 1;
	accessor accessed = 1;
	constructor(private property: string, public withDefault = 1, plain: string) {
		this.inConstructor = 1;
		if (plain) { this.nested = 1; (this as any).cast = 1; }
		this.compound += 1;
		this.assignedTwice = 1;
		const arrow = () => { this.inArrow = 1; };
		class Inner { constructor() { this.inInner = 1; } }
		[arrow, Inner];
	}
	get getter() { return 1; }
	set setter(value: number) {}
	method() {
		return [this.declared, this.quoted, this.computed, this.#secret, this.property, this.withDefault, this.plain,
			this.accessed, this.inConstructor, this.nested, this.cast, this.compound, this.inArrow, this.inInner,
			this.getter, this.setter, this.method, this.constructor, this.other, this['undeclaredComputed'],
			this!.first, this?.second, (this as any).third, (<any>this).fourth, this.deep.er.er, this.called()];
	}
	assigned() {
		this.newField = 1;
		this.newField = 2;
		this.another ||= 1;
		(this as any).castAssigned = 1;
		({a: this.destructured} = {a: 1});
		const later = () => { this.late = 1; };
		function own(this: any) { this.unrelated = 1; }
		return [later, own];
	}
	static staticMethod() { return this.undeclaredStatic; }
	static { this.undeclaredStatic = 1; }
	static staticField = this.undeclaredStatic;
	[this.key]() {}
	field = this.undeclaredInField;
	arrow = () => { this.inFieldArrow = 1; };
	@(this.decorator) decorated() {}
}
class Child extends Foo { method() { return this.anything as never; } }
class NoIndent {
method() { this.x = 1; }
}
class OneLine { method() { this.x = 1; } }
	class Commented { // on the line of the brace
		method() { this.x = 1; }
	}
	class CommentedAbove {
		// about the method
		/* more */ method() { this.x = 1; }
	}
abstract class Abstract {
	abstract field: string;
	abstract method(): void;
	abstract accessor accessed: string;
	declare ambient: string;
	optional?: string;
	constructor();
	constructor(readonly parameter?: string) { this.real = 1; }
	use() { return [this.field, this.method, this.accessed, this.ambient, this.optional, this.parameter, this.real, this.missing]; }
}
interface Merged { fromInterface: string; }
class Merged { use() { return this.fromInterface; } }
class Indexed { [key: string]: any; use() { return this.anything; } }
const expression = class {
  method() { this.é = 1; this.constructor = 1 as never; }
};
this.outside;
function plain(this: any) { this.outside = 1; }
