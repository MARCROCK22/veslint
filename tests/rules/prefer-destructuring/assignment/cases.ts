// prefer-destructuring: a variable that takes one property or one element of something.
interface Shape {
  foo: string;
  bar: number;
  0: string;
  baz: { qux: string };
  legacy: boolean;
}
declare const object: Shape;
declare const array: string[];
declare const tuple: [string, number];
declare const anyValue: any;
declare const text: string;
declare const union: string[] | Set<string>;
declare const mixedUnion: string[] | { 0: string };
declare const indexable: { [index: number]: string };
declare const index: number;
declare function getObject(label?: string): Shape;

function declarations() {
  const foo = object.foo;
  const bar = object['bar'];
  const baz = object.baz.qux;
  const qux = object.baz.qux;
  const renamed = object.foo;
  const first = array[0];
  const second = tuple[1];
  const fromAny = anyValue[0];
  const character = text[0];
  const zero = object[0];
  const indexed = indexable[0];
  const fromUnion = union[0];
  const fromMixedUnion = mixedUnion[0];
  const viaVariable = array[index];
  const negative = array[-1];
  const fraction = array[1.5];
  const big = array[0n];
  const stringIndex = array['0'];
  const exponent = array[1e0];
  const hexadecimal = array[0x1];
  const { length } = array;
  const [head] = array;
  var legacy = object.legacy;
  let uninitialized;
  return [foo, bar, baz, qux, renamed, first, second, fromAny, character, zero, indexed, fromUnion,
    fromMixedUnion, viaVariable, negative, fraction, big, stringIndex, exponent, hexadecimal, length,
    head, legacy, uninitialized];
}
function annotated() {
  const foo: string = object.foo;
  const first: string = array[0];
  const zero: string = object[0];
  const { bar }: Shape = object;
  const [head]: string[] = array;
  return [foo, first, zero, bar, head];
}
function expressions() {
  const foo = object?.foo;
  const bar = object!.bar;
  const baz = (object as Shape).baz;
  const legacy = (anyValue, object).legacy;
  const qux = getObject().baz.qux;
  return [foo, bar, baz, legacy, qux];
}
function comments() {
  const foo = /* before */ object.foo;
  const bar = object /* between */.bar;
  const baz = getObject(/* inside */ 'x').baz;
  const legacy = (object.legacy);
  const qux = object.baz[`qux`];
  const template = object[`foo`];
  return [foo, bar, baz, legacy, qux, template];
}
function assignments() {
  let foo;
  let bar;
  let first;
  let other;
  let zero;
  let count = 0;
  foo = object.foo;
  bar = object['bar'];
  first = array[0];
  other = object.foo;
  zero = object[0];
  count += object.bar;
  ({ foo } = object);
  [first] = array;
  (foo) = object.foo;
  object.baz.qux = object.foo;
  array[0] = array[1];
  foo = getObject().foo;
  foo = object?.foo;
  return [foo, bar, first, other, zero, count];
}
class Base {
  foo = 'base';
  0 = 'zero';
}
class Derived extends Base {
  #secret = 1;
  bar = 2;
  method() {
    const foo = super.foo;
    const secret = this.#secret;
    const bar = this.bar;
    const zero = super[0];
    let later;
    later = this.bar;
    return [foo, secret, bar, zero, later];
  }
}
async function disposables(holder: { resource: Disposable; items: Disposable[] }) {
  using resource = holder.resource;
  using first = holder.items[0];
  await using other = holder.items[1];
  return [resource, first, other];
}
for (let first = array[0], foo = object.foo; index < 1; ) {
  void first;
  void foo;
}
export { declarations, annotated, expressions, comments, assignments, Derived, disposables };

// The object of the access in the fix, and every parent.
namespace More {
  const a1 = anyValue, foo = anyValue.foo, bar = anyValue.bar as string, baz = <string>anyValue.baz, qux = anyValue.qux!, length = (anyValue.length satisfies number);
  const viaAs = (anyValue as any).viaAs, viaAngle = (<any>anyValue).viaAngle, viaNonNull = anyValue!.viaNonNull, viaSatisfies = (anyValue satisfies any).viaSatisfies;
  const viaInstantiation = (getObject<string>).viaInstantiation, viaSequence = (anyValue, object).viaSequence, viaAssign = (anyValue = object).viaAssign;
  const viaArrow = (() => {}).viaArrow, viaConditional = (anyValue ? object : object).viaConditional, viaLogical = (anyValue || object).viaLogical, viaCoalesce = (anyValue ?? object).viaCoalesce;
  const viaFunction = function () {}.viaFunction, viaClass = class {}.viaClass, viaObject = {}.viaObject, viaArray = [].viaArray, viaTemplate = `${anyValue}`.viaTemplate, viaRegExp = /a/.viaRegExp;
  const viaNew = new Date().viaNew, viaNewBare = new Date.viaNewBare, viaImport = import.meta.viaImport, viaThis = this.viaThis, viaUnary = (-anyValue).viaUnary, viaUpdate = (anyValue++).viaUpdate;
  const viaBinary = (anyValue + 1).viaBinary, viaPower = (anyValue ** 2).viaPower, viaTagged = anyValue`a`.viaTagged, viaTypeof = (typeof anyValue).viaTypeof, viaDynamic = import('a').viaDynamic;
  const viaChain = anyValue?.a.viaChain, viaChain2 = (anyValue?.a).viaChain2, viaComputed = anyValue['viaComputed'], viaTemplateKey = anyValue[`viaTemplateKey`], [viaPattern] = anyValue[0], { viaPattern2 } = anyValue.viaPattern2;
  const typed: string = anyValue.typed, commented = anyValue /* a */ .commented, commented2 = anyValue. /* b */ commented2, commented3 = /* c */ anyValue.commented3, commented4 /* d */ = anyValue.commented4;
  const inside = getObject(/* a */).inside, inside2 = getObject(/* a */) /* b */ .inside2, after = anyValue.after /* e */;
  const quoted = anyValue["quoted"], one = anyValue['1'], number = anyValue[1], minus = anyValue[-1], plus = anyValue[+1], big = anyValue[1n], fraction = anyValue[0.5], large = anyValue[1e21], nan = anyValue[NaN], str = anyValue['str' as const];
  let definite!: any; let without; var viaVar = anyValue.viaVar;
  definite = anyValue.definite; definite = anyValue[0]; definite += anyValue[0]; definite ||= anyValue.definite; definite = anyValue?.definite; definite = anyValue?.[0]; (definite as any) = anyValue.definite; definite! = anyValue.definite;
  anyValue.a = anyValue.a; anyValue[0] = anyValue[0]; [definite] = anyValue[0]; ({ definite } = anyValue.definite); without = definite = anyValue.definite;
  const enumMember = Members.enumMember; enum Members { enumMember }
  export const exported = anyValue.exported; export let viaLet = anyValue[0];
  for (const inLoop = anyValue.inLoop; ;) {} for (const x of anyValue.x) { const y = x.y; }
  class Fields extends Base { #p = 1; foo = anyValue.foo; static bar = anyValue[0]; m(a = anyValue.a) { const foo = super.foo; const p = this.#p; const p2 = this.#p[0]; const zero = super[0]; const m = this.m, constructor = this.constructor; } }
  declare const declared: any; declare let ambient;
  const ñ = anyValue.ñ, \u0061bc = anyValue.abc, abd = anyValue.\u0061bd;
  using resource = anyValue.resource;
}
