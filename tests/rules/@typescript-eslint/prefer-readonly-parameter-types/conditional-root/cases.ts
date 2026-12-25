// prefer-readonly-parameter-types: the branches of a conditional type as its declaration writes them
// (`type.root.node`), for types whose declaration no annotation leads to.
interface Mutable {
  a: number;
}
interface Frozen {
  readonly a: number;
}
declare function choose<T, V>(value: T, other: V): T extends string ? V : never;
declare function written<T>(value: T): T extends string ? Mutable : never;
declare const mutable: Mutable;

// A parameter without an annotation: its type comes from its default value or from the context.
function defaults<U>(own: U) {
  const inner = (a = choose(own, mutable), b = written(own), c = [choose(own, mutable)] as const) => [a, b, c];
  return inner;
}
declare function each<T>(value: T, run: (item: T extends string ? Mutable : never) => void): void;
declare function eachOther<T, V>(value: T, other: V, run: (item: T extends string ? V : never) => void): void;
function contextual<U>(own: U) {
  each(own, item => void item);
  eachOther(own, mutable, item => void item);
  eachOther(own, mutable, (item, ...rest: readonly string[]) => void [item, rest]);
}

// Through what an `infer` gives.
type Element<T> = T extends readonly (infer E)[] ? E : never;
type Returned<T> = T extends (...parameters: never) => infer R ? R : never;
type Conditional<T, V> = T extends string ? V : never;
type ConditionalWritten<T> = T extends string ? Mutable : never;
function inferred<U>(
  a: Element<readonly Conditional<U, Mutable>[]>,
  b: Element<readonly ConditionalWritten<U>[]>,
  c: Returned<() => Conditional<U, Mutable>>,
  d: Returned<() => ConditionalWritten<U>>,
  e: Awaited<Promise<Conditional<U, Mutable>>>,
) {}

// A `typeof`, an import type, `this`, an indexed access.
function queries<U>(own: U) {
  const value = choose(own, mutable);
  const declared = written(own);
  function inner(a: typeof value, b: typeof declared, c: readonly [typeof value], d: { readonly a: typeof value }) {}
  return inner;
}
function imported<U>(
  a: import('./other').Chosen<U, Mutable>,
  b: import('./other').Written<U>,
  c: ReturnType<typeof import('./other').choose<U, Mutable>>,
) {}
interface Holder<T, V> {
  readonly one: T extends string ? V : never;
  readonly two: T extends string ? Mutable : never;
  readonly 3: T extends string ? V : never;
}
function indexed<U, K extends 'one' | 'two'>(
  a: Holder<U, Mutable>['one'],
  b: Holder<U, Mutable>['two'],
  c: Holder<U, Mutable>['one' | 'two'],
  d: Holder<U, Mutable>[3],
  e: Holder<U, Mutable>[keyof Holder<U, Mutable>],
  f: Holder<U, Mutable>[K],
  g: Holder<U, Frozen>['one'],
) {}
class Self<T> {
  readonly value!: this extends { readonly tag: string } ? T : never;
  readonly other!: this extends { readonly tag: string } ? Mutable : never;
  method(a: this['value'], b: this['other'], c: Self<Mutable>['value'], d: this) {}
}

// A tuple with a rest element, and one the type arguments spread.
type Spread<T extends readonly unknown[]> = readonly [first: string, ...rest: T];
function tuples<U>(
  a: readonly [string, ...Conditional<U, Mutable>[]],
  b: readonly [string, ...(readonly ConditionalWritten<U>[])],
  c: Spread<readonly [Conditional<U, Mutable>]>,
  d: Spread<readonly [ConditionalWritten<U>, U]>,
) {}

// A member inherited through an alias, an intersection, a mapped type.
type Base<T> = { readonly inherited: T extends string ? Mutable : never };
type BaseOf<T, V> = { readonly inherited: T extends string ? V : never };
interface Child<T> extends Base<T> {
  readonly own: string;
}
interface ChildOf<T> extends BaseOf<T, Mutable> {
  readonly own: string;
}
class ChildClass<T> implements ChildOf<T> {
  readonly own = '';
  readonly inherited!: BaseOf<T, Mutable>['inherited'];
}
function inherited<U>(
  a: Child<U>,
  b: ChildOf<U>,
  c: ChildClass<U>,
  d: Base<U> & { readonly more: 1 },
  e: BaseOf<U, Mutable> & { readonly more: 1 },
  f: Readonly<Child<U>>,
  g: Pick<ChildOf<U>, 'inherited'>,
  h: { readonly [K in 'x' | 'y']: Conditional<U, Mutable> },
) {}

// A branch that names the type the condition checks.
interface Named {
  readonly name: string;
}
type Narrow<T> = string extends keyof T ? string : number;
type NarrowCheck<T> = Named extends T ? Named : Frozen;
type NarrowMutable<T> = Mutable extends T ? Mutable : Frozen;
function narrowed<U>(a: Narrow<U>, b: NarrowCheck<U>, c: NarrowMutable<U>, d: { readonly a: Narrow<U> }) {
  const inner = (e = null! as Narrow<U>, f = [null! as NarrowCheck<U>] as const) => [e, f];
  return inner;
}

export { choose, contextual, defaults, imported, indexed, inferred, inherited, narrowed, queries, Self, tuples, written };
