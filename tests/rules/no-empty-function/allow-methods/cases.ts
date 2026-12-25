// More: names of the functions, things that are not empty, and what typescript-estree does.
declare function dec(...args: unknown[]): any;
declare class Base { method(): void; }
class Names extends Base {
  #priv() {}
  static #spriv() {}
  static async *gen() {}
  '#str'() {}
  [Symbol.iterator]() {}
  ['computed']() {}
  0x10n() {}
  1e1() {}
  '\u{1F600}'() {}
  '😀'(): void {}
  accessor acc = () => {};
  accessor acc2 = function () {};
  field = function named() {};
  static arrow = async () => {};
  #privField = () => {};
  @dec decorated() {}
  @dec
  // between
  decorated2() {}
  override method() {}
  overload(a: string): void;
  overload(a?: string) {}
  withComment() { /* c */ }
  withLineComment() {
    // c
  }
  withEmptyStatement() { ; }
  constructor(public readonly x: string) { super(); }
}
abstract class AbstractField {
  abstract x: () => void;
}
const objectMethods = {
  get a() {},
  set a(v) {},
  async *b() {},
  c: async function* () {},
  'd e'() {},
  [`tmpl`]() {},
};
export default function () {}
const arrowWithType = (): void => {};
const expressionBody = () => 0;
function outer() {
  function inner() {}
  return () => {};
}
class OnlyParameterProperty {
  constructor(private a: string) {}
}
class OverrideParameterProperty extends Base {
  constructor(override readonly b: string) {
    super();
  }
}
class ConstructorOverloads {
  constructor(a: string);
  constructor(a?: string) {}
  static constructor() {}
  'constructor'() {}
}

// A comment after the `}` of a body without `;`, which tree-sitter puts in the block.
class TrailingComments {
  method() {} // comment
  field = () => {} // comment
}
const trailing = async () => {} /* block comment */
// Methods named `constructor` that are not constructors.
class NotConstructors {
  *constructor() {}
  get constructor() {}
}

// What ESLint's own rule reads in the parent of the function.
class Parents extends Base {
  @dec @dec() get deco() {}
  private constructor(private a: string, b: number) {}
}
class Parents2 { public constructor() {} }
class Parents3 { constructor(a = () => {}, { b } = { b() {} }) {} }
class Parents4 { @dec field = () => {}; override over = function () {}; @dec accessor acc = () => {}; @dec async *both() {} @dec *generator() {} override *generator2() {} }
const wrappers = [(() => {}) as () => void, <any>function () {}, (() => {})!, (() => {}) satisfies () => void];
export const exported = async function* named() {};
namespace Space { export function inSpace() {} }
enum Color { Red = (() => {}) as any }
declare function noBody(): void;
type FunctionType = () => {};
const generic = <T,>(a: T) => {};
const typeGuard = (a: unknown): a is string => {};
label: { function inLabel() {} }
class StaticBlock { static {} static { function inBlock() {} } }
export default (() => {});
