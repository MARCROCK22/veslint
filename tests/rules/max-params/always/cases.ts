declare function dec(...args: unknown[]): any;
function a(p1, p2, p3, p4) {}
function b(p1, p2, p3) {}
function c(this: void, p1, p2, p3) {}
function d(this: Window, p1, p2, p3) {}
function e(this, p1, p2, p3) {}
function f(this: void, p1, p2, p3, p4) {}
function g<T, U>(p1: T, p2: U, p3, p4 = 1, ...p5: number[]) {}
function h({ x, y }, [z], w?, ...rest) {}
const arrow = (p1, p2, p3, p4) => {};
const arrowAsync = async (p1, p2, p3, p4) => {};
const arrowBody = (p1, p2, p3, p4) => (x) => x;
const arrowGeneric = <T,>(p1: T, p2, p3, p4): T => p1;
const expression = function (p1, p2, p3, p4) {};
const named = function name(p1, p2, p3, p4) {};
const generator = function* (p1, p2, p3, p4) {};
function overload(p1, p2, p3, p4): void;
function overload(p1, p2, p3, p4?): void {}
declare function declared(p1, p2, p3, p4): void;
declare function declaredThis(this: void, p1, p2, p3): void;
type FunctionType = (p1, p2, p3, p4) => void;
type FunctionTypeThis = (this: void, p1, p2, p3) => void;
type GenericFunctionType = <T extends (x: number) => void>(p1: T, p2, p3, p4) => (y: number) => void;
type ConstructorType = new (p1, p2, p3, p4) => object;
interface Shape {
  method(p1, p2, p3, p4): void;
  property: (p1, p2, p3, p4) => void;
  (p1, p2, p3, p4): void;
  new (p1, p2, p3, p4): Shape;
}
class Klass {
  constructor(public p1, private p2, p3, p4) {}
  method(p1, p2, p3, p4) {}
  async *asyncGenerator(p1, p2, p3, p4) {}
  static staticMethod(p1, p2, p3, p4) {}
  #hidden(p1, p2, p3, p4) {}
  ['computed'](p1, p2, p3, p4) {}
  [String(1)](p1, p2, p3, p4) {}
  'quoted name'<T>(p1: T, p2, p3, p4) {}
  @dec decorated(p1, p2, p3, p4) {}
  overloaded(p1, p2, p3, p4): void;
  overloaded(p1, p2, p3, p4?) {}
  field = (p1, p2, p3, p4) => {};
  functionField = function (p1, p2, p3, p4) {};
  accessor acc = (p1, p2, p3, p4) => {};
  typed: (p1, p2, p3, p4) => void = () => {};
}
abstract class Abstract { abstract method(p1, p2, p3, p4): void }
const object = {
  method(p1, p2, p3, p4) {},
  property: function (p1, p2, p3, p4) {},
  arrow: (p1, p2, p3, p4) => {},
  'ñ 😀'(p1, p2, p3, p4) {},
};
export default function (p1, p2, p3, p4) {}
function /* a */ commented /* b */ (p1, p2, p3, p4) {}
const typedArrow: (p1, p2, p3, p4) => void = (p1, p2) => {};
const emoji = '😀', after = (p1, p2, p3, p4) => '😀';
const cast = ((p1, p2, p3, p4) => {}) as unknown;
