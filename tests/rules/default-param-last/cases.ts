declare function dec(...args: unknown[]): any;
function a(x = 1, y: number) {}
function b(x: number, y = 1) {}
function c(x = 1, y = 2, z: number) {}
function d(x = 1, y: number, z = 3) {}
function e(x = 1, ...rest: number[]) {}
function f(x: number | undefined, y?: number, z = 1) {}
function g(x?: number, y: number) {}
function h(x?: number, y?: number, z: number) {}
function i(x?: number, y?: number) {}
function j({ x } = { x: 1 }, y: number) {}
function k([x]: number[] = [1], y: number) {}
function l({ x }?: { x: number }, y: number) {}
function m(this: void, x = 1, y: number) {}
function n(x: number = 1, y: number) {}
function o(/* before */ x = 1 /* after */, /* y */ y: number) {}
function p(ñ = '😀', y: number) {}
function overload(x?: number, y: number): void;
function overload(x?: number, y?: number): void {}
declare function declared(x?: number, y: number): void;
type Type = (x?: number, y: number) => void;
const arrow = (x = 1, y: number) => {};
const arrowAsync = async (x = 1, y: number) => {};
const expression = function (x = 1, y: number) {};
const generator = function* (x = 1, y: number) {};
const nested = (x = (y = 1, z: number) => {}, w: number) => {};
class Klass {
  constructor(public x = 1, private y: number) {}
  method(x = 1, y: number) {}
  static s(x?: number, y: number) {}
  field = (x = 1, y: number) => {};
  @dec decorated(@dec x = 1, @dec() y: number) {}
  abstractLike?(x?: number, y: number): void;
}
class Optional { constructor(public readonly x?: string, y: number) {} }
class Protected { constructor(protected x: string, public override y?: string, private readonly z = 1) {} }
abstract class Abstract { abstract method(x?: number, y: number): void }
const object = { method(x = 1, y: number) {}, set value(x: number) {}, property: (x = 1, y: number) => {} };
export default function (x = 1, y: number) {}
interface Shape { method(x?: number, y: number): void; new (x?: number, y: number): Shape }
