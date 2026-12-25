class Base { static x = 1; static m() { return 1; } }
class Foo extends Base {
	static y = 1;
	static m() { return [this.y, Foo.y, Base.x, super.x]; }
}
class Self extends Foo { static m() { return [Self.x, Foo.x, Foo, Foo?.x]; } }
