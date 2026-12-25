declare const a: any, b: any, c: any;
export {};

a();
a(b);
a(b());
a(b(c()));
a(() => b());
a(() => b(c()));
new a(new b());
a(b()).c(b());
a(a(b()).c(b()));
