// `this` and `super` become the names of the class and of the superclass.
class Base { static x = 1; static m() { return 1; } }

class Foo extends Base {
	static #secret = 1;
	static y = 1;
	static m() {
		const object = {a: this, b: this.y, this: this};
		const arrow = () => this.y;
		function own(this: any) { return this.y; }
		super.m();
		super.x = 1;
		super.x++;
		super['m']();
		this.y = 1;
		(this as any).y++;
		this();
		new this();
		(this as any)`text`;
		this.#secret;
		#secret in this;
		return [object, arrow, own, this!, this as unknown, super.x, () => super.m()] as never;
	}
	static shadowed(Foo: number, Base: number) { return [this.y, super.x, Foo, Base]; }
	static { this.y = 2; super.m(); }
	static field = this.y;
	method() { return [this, super.toString()]; }
}

const Named = class { static x = 1; static m() { return this.x; } };
const Extended = class extends Named { static m() { return this.x + super.m(); } };
export default class extends (class { static z = 1; }) { static z2() { return [this.z2, super.z]; } }
const {a = class { static m() { return this; } }} = {} as any;
class Mixed extends (Base as any).Other { static m() { return super.x; } }
