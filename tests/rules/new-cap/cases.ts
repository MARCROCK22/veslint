declare const a: any, foo: any, Foo: any, éa: any, Éa: any, _x: any, $x: any, ǅ: any;
new a(); new A(); new foo.bar(); new foo.Bar(); new foo['bar'](); new foo[`bar`](); new foo[a](); new foo.bar; new (foo.bar)(); new (foo.bar())();
new éa(); new Éa(); new _x(); new $x(); new ǅ(); new 𐐨(); new 𐐀(); new a<string>(); new foo.bar<string>(); new (a as any)(); new (class {})(); new (function () {})();
new foo!.bar(); new (foo!)(); new this.bar(); new (foo?.bar)(); new foo[1](); new foo['']();
A(); Foo(); foo.Bar(); foo['Bar'](); foo[`Bar`](); foo[Foo](); Foo.bar(); foo.bar.Baz(); foo?.Bar(); Foo?.(); foo?.Bar?.(); (foo?.Bar)(); (foo.Bar)(); Foo<string>(); foo.Bar<string>();
éa(); Éa(); ǅ(); 𐐀(); 𐐨(); _X(); $X(); foo!.Bar(); Foo!(); (Foo as any)(); this.Bar(); super_.Bar();
Array(1); Boolean(1); Date(); Error(); Function(); Number(1); Object(1); RegExp('a'); String(1); Symbol(); BigInt(1); Map(); Promise();
Array<string>(1); Array?.(1); (Array)(1); globalThis.Array(1); window.Array(1); self.Array(1); global.Array(1); globalThis?.Array(1); globalThis['Number'](1); foo.Array(1); foo.String(1); globalThis.foo.Array(1); globalThis.globalThis.Array(1);
Date.UTC(2020, 0); Date['UTC'](2020, 0); Date?.UTC(2020, 0); globalThis.Date.UTC(2020, 0); globalThis?.Date?.UTC(2020, 0); (Date).UTC(1); foo.UTC(); UTC(); foo.Date.UTC(1);
function shadow(Array: any, Date: any, globalThis: any, window: any) { Array(1); Date.UTC(1); globalThis.Array(1); window.Date.UTC(1); }
{ const String = foo; String(1); class Error {} Error(); let self = foo; self.Number(1); }
@Decorator() class Decorated { @Input() property = Foo(); @foo.Output() method(@Inject() p: any) { return super.Method(); } }
@Decorator class Plain {}
class Derived extends Foo() { constructor() { super(); super.Bar(); new super.bar(); } }
Foo`a`; foo.Bar`a`; import('./Module'); Foo(Bar(new baz()));
type T = ReturnType<typeof Foo>; let typed: Array<string> = Array<string>();
new Foo(); new foo.Bar; foo(); foo.bar(); foo[`a${1}`](); foo[/Bar/ as any](); foo[null as any](); foo[/a/](); new foo[null]();
export = Foo();
