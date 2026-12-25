declare const a: any, b: any, c: any, d: any, e: any;
export {};

a(b(c(1)));
a(b(c(d(1))));
a(b(c(d(e(1)))));
a(b(c(d(1), d(2)), d(3)), e(c(d(1))));
new a(new b(new c(new d())));
new a(b(new c(d)));
new a(b(new c(d`x`, d())));
a(b(c())).x(d());
a(b(c(d()))).x(b(c(d(e()))));
a.b(c.d(a.b(c.d(1))));
a?.(b?.(c?.(d?.(1))));
a(b(c((d as any)(1))));
a(b(c((d(1) as string))));
a(b(c(d(1)!)));
a(b(c(...d(1))));
a(b(c([d(1)], { x: d(1) })));
a(b(c(`${d(1)}`)));
a(b(c(import('a'))));
a(b(c(d(1).x.y)));
a(b(c(d(1)())));
a(b(c)(d(1)));
a(b)(c)(d)(e(1));

// Functions, classes and static blocks start again.
a(b(c(() => d(e(a(1))))));
a(b(c(() => d(e(a(b(1)))))));
a(b(c(function () { return d(e(a(b(1)))); })));
a(b(c((x = d(1)) => x)));
a(b(c(class { x = d(1); static { d(e(a(b(1)))); } })));
a(b(c(class extends d(1) {})));
class Decorated { @a(b(c(d(1)))) method() { return a(b(c(d(1)))); } @a(b(c(1))) x = 1; }
a(Decorated);

// Types and enums.
enum E { A = a(b(c(d(1)))) }
type T = typeof a;
a(b(c(d<T>(E.A))));
export default a(b(c(d(1))));
