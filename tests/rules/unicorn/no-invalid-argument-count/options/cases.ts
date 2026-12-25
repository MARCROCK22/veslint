declare const foo: any, Foo: any, x: any, a: any, two: any, any: any, anything: any, args: any[];
foo(); foo(1); foo(1, 2); foo(...args); foo(1, 2, ...args); foo?.(1, 2); (foo as any)(1, 2);
foo.bar(); foo.bar(1, 2, 3); foo['bar'](); foo?.bar(); globalThis.foo(1, 2);
new Foo(); new Foo(1); new Foo(1, 2); new Foo(1, 2, 3); Foo();
x.baz(1); x.y.baz(1); x.baz(1, 2, 3); new x.Deep(1, 2); this.qux(1);
parseInt('1', 2); parseInt('1'); globalThis.parseInt('1', 2); a.b.c(1); a.b.c(1, 2); a.b.d(1);
two(); two(1, 2, 3); any(1, 2, 3); anything(); { const foo = (a: number) => a; foo(1, 2); const parseInt = () => 1; parseInt(1, 2); }
Math.abs();
class A { m() { this.qux(1); this.baz(); } qux() {} baz() {} }
export {};
