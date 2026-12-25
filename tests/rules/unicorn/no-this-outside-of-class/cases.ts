this;
this.x;
type Outside = typeof this;
const object = {a: this, b() { return this; }, c: () => this, get d() { return this; }};
function declaration() { return this; }
function explicit(this: Date) { return () => this; }
const expression = function () { return () => this; };
class Foo extends (this as any) {
	field = this;
	arrow = () => this;
	static { this; }
	static staticField = [this, function () { return this; }];
	accessor accessed = this;
	[this.key] = 1;
	@(this.decorator) method(a = this) { return this; }
	constructor() { super(); this; function own() { this; } }
	typed(): typeof this { return this; }
	nested() { return {method() { return this; }}; }
}
enum E { A = this as any }
namespace N { this; }
export {object, declaration, explicit, expression, Foo, E, N};
