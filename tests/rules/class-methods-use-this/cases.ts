interface Bar { method(): void }
declare function dec(...args: unknown[]): any;
declare const key: string;
class Base { a() {} b() { return this; } }
class Plain {
  constructor() {}
  method() {}
  async asyncMethod() {}
  *generatorMethod() {}
  async *asyncGenerator() {}
  get getter() { return 1; }
  set setter(value: number) {}
  static staticMethod() {}
  static { function inStatic() { return this; } inStatic(); }
  'quoted name'() {}
  42() {}
  1n() {}
  0x10() {}
  ['computed']() {}
  [`template`]() {}
  [key]() {}
  [key + 'x']() {}
  #hidden() {}
  get #hiddenGetter() { return 1; }
  ñandú() {}
  /* comment */ commented /* inside */ () {}
  '😀'(a: string) {} emoji() {}
}
class Typed<T> extends Base implements Bar {
  method(): void {}
  generic<U>(value: U): U { return value; }
  overload(a: string): void;
  overload(a: number): void;
  overload(a: unknown): void {}
  optional?(): void;
  private secret() {}
  protected guarded() {}
  public open() {}
  override a() {}
  override b() { return super.b(); }
  @dec decorated() {}
  @dec() @dec(() => this) decoratedCall() {}
  thisType(): this { return null as unknown as this; }
  thisQuery(a: typeof this.method) {}
  thisParameter(this: Typed<T>) {}
  assertion(x: unknown): asserts x is string {}
  nested() { return () => { return this; }; }
  nestedFunction() { return function (this: unknown) { return this; }; }
  nestedClass() { return class { inner = this; [this.key()]() { return 1; } }; }
  key(): string { return ''; }
  inDefault(a = this) {}
  inDecorator(@dec(this) a: number) {}
}
abstract class Abstract {
  abstract method(): void;
  abstract property: () => void;
  concrete() {}
  abstract accessor field: number;
}
declare class Declared { method(): void; field: number }
class Fields {
  plain = 1;
  arrow = () => {};
  asyncArrow = async () => {};
  func = function () {};
  named = function name() {};
  gen = function* () {};
  usesThis = () => this;
  nestedArrow = () => () => this;
  readonly readonlyArrow = (): void => {};
  private privateArrow = () => {};
  static staticArrow = () => {};
  declare declared: () => void;
  #hash = () => {};
  'quoted' = () => {};
  [key] = () => {};
  ['x'] = () => {};
  typed: (this: Fields) => void = () => {};
  asserted = (() => {}) as () => void;
  satisfied = (() => {}) satisfies () => void;
  parenthesized = (() => {});
  call = dec(() => {});
  accessor acc = () => {};
  accessor accFunction = function () {};
  accessor #accHash = () => {};
  static accessor accStatic = () => {};
  override over = () => {};
  @dec decoratedField = () => {};
}
const expression = class { method() {} };
const named = class Named { method() {} static other() {} };
class KeyFunction { [(function () { return 'a'; })()]() { return this; } [String(() => 1)] = 1; }
const object = { method() {}, get a() { return 1; }, arrow: () => {}, inner: class { m() {} } };
export default class { method() {} }
export class WithThisInKey { [String(this)]() {} }
namespace Space { export class Inner { method() {} } }
enum Color { Red = (() => 1)() }
function outer() { class Local { method() {} uses() { return this; } } return Local; }
