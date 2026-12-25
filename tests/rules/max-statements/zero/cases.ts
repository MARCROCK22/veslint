// Every kind of function of TypeScript.
declare function dec(): any;
declare function param(): any;
declare const key: string;
declare const shorthand: () => void;
declare function ambient(a?: number): void;
export function declared(a: number, b = 1): number {
  return a + b;
}
export default function () {
  return 1;
}
export async function* generated<T extends string>(x: T): AsyncGenerator<T> {
  yield x;
}
export function overloaded(a: string): string;
export function overloaded(a: number): number;
export function overloaded(a: string | number) {
  return a;
}
export const arrow = <T,>(x: T) => x;
export const asyncArrow = async (x: number) => {
  await x;
};
export const single = async (x: number) => x;
export const bare = [1].map(x => x);
export const named = function inner() {
  return 1;
};
export const generic = function <T extends (a: number) => void>(x: T) {
  return x;
};
export const typed: (a: number) => number = (a): number => a;
export const cast = (function () {}) as () => void;
export const checked = (() => {}) satisfies () => void;
export const sure = (() => 1)!;
export type Fn = (a: number) => void;
export type Ctor = new (a: number) => object;
export interface Callable {
  (a: number): void;
  new (a: number): Callable;
  method(a: number): void;
  get value(): number;
  set value(a: number);
}
export abstract class Shape<T> {
  #secret = () => 1;
  static #hidden = function () {
    return 2;
  };
  accessor level = () => 3;
  static accessor shared = function () {
    return 4;
  };
  field = 1;
  empty;
  protected readonly typed: number = 2;
  declare ambient: () => void;
  ['computed' + 1] = () => 5;
  [`template`] = () => 6;
  42 = () => 7;
  static async = async () => 8;
  called = (function () {
    return 9;
  })();
  constructor(
    private readonly a: number,
    public b = 2,
  ) {}
  get size(): number {
    return this.a;
  }
  set size(value: number) {}
  static async load<U>(this: void, u: U) {}
  static *all() {}
  async *stream() {}
  #private() {}
  static #privateStatic() {}
  get #x() {
    return 1;
  }
  set #x(v) {}
  'quoted name'() {}
  [Symbol.iterator]() {}
  [key]() {}
  optional?(): void;
  abstract area(): number;
  abstract get edge(): number;
  abstract field2: T;
  overload(a: string): void;
  overload(a: number): void;
  overload(a: unknown) {}
  static {
    const a = 1;
    a;
  }
  @dec() decorated(@param() p: number) {}
  @dec()
  static /* c */ override = () => 10;
  static constructor() {}
}
export const object = {
  method() {},
  async am() {},
  *gen() {},
  get g() {
    return 1;
  },
  set g(v) {},
  arrow: () => 1,
  fn: function () {},
  named: function n() {},
  ['c' + 1]() {},
  [key]: () => {},
  'str'() {},
  1() {},
  async *[Symbol.asyncIterator]() {},
  shorthand,
  'with "quotes"': async function* () {},
  constructor() {},
};
export enum Computed {
  A = (() => 1)(),
}
export namespace Inner {
  export function inside() {}
}
