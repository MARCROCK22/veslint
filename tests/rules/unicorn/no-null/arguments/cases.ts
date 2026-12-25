export {};
declare const foo: any, bar: any, value: string;
foo(null);
foo(bar, null);
foo?.(null);
foo?.bar?.(null);
foo((null));
foo(null as any);
foo(null!);
new foo(null);
new foo(bar, null);
foo([null]);
foo(bar ?? null);
foo(...[null]);
foo({ a: null });
foo(null == bar);
foo(null as any == bar);
null(foo);
new Map([[null, null]]);
foo`${null}`;
import(null);
class Derived extends foo { constructor() { super(null); } }
if (foo === null) {}
document.body.onclick = null;
document.body.id = null;
function read(): string | null { return null; }
foo<null>(null);
