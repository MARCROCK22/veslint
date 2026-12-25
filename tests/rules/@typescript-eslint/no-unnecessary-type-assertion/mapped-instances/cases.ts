// no-unnecessary-type-assertion: the type an instance of a generic mapped type maps over (its
// modifiersType), when no alias tells its type arguments and its template does not index it.
interface ReadonlyPoint {
  readonly x: number;
}
interface Point {
  x: number;
}
interface PointAgain {
  x: number;
}
declare function mapText<T>(value: T): { [K in keyof T]: string };
declare function mapMaybe<T>(value: T): { [K in keyof T]?: string };
declare function mapNested<T>(value: T): { [K in keyof T]: { [L in keyof T]: string } };
declare function mapSome<T, K extends keyof T>(value: T, ...keys: K[]): { [P in K]: string };
declare function mapNames<K extends string>(...keys: K[]): { [P in K]: string };
declare function mapRenamed<T>(value: T): { [K in keyof T as `${K & string}`]: string };
declare const both: ReadonlyPoint & Point;
declare const mutable: Point & PointAgain;
declare const frozen: ReadonlyPoint;

// Readonly in only some parts of an intersection.
const a = mapText(both) as { readonly x: string };
const b = mapText(both) as { x: string };
const c = mapText(mutable) as { readonly x: string };
const d = mapText(mutable) as { x: string };
const e = mapText(frozen) as { readonly x: string };
const f = mapText(frozen) as { x: string };
const g = mapMaybe(both) as { readonly x?: string };
const h = mapMaybe(both) as { x?: string };
const i = mapNested(both).x as { readonly x: string };
const j = mapNested(both).x as { x: string };
const k = mapSome(both, 'x') as { readonly x: string };
const l = mapSome(both, 'x') as { x: string };
const m = mapNames('x') as { readonly x: string };
const n = mapNames('x') as { x: string };
const o = mapRenamed(both) as { readonly x: string };
const p = mapRenamed(both) as { x: string };

// A property that is a namespace, and the `length` of a readonly tuple.
namespace Outer {
  export namespace x {
    export const value = 1;
  }
}
declare const tuple: readonly [number, ...number[]];
const q = mapText(Outer) as { readonly x: string };
const r = mapText(Outer) as { x: string };
const s = mapSome(tuple, 'length') as { readonly length: string };
const t = mapSome(tuple, 'length') as { length: string };

// The member of a generic class or interface, declared as a mapped type.
class Box<T> {
  mapped!: { [K in keyof T]: string };
  indexed!: { [K in keyof T]: T[K] };
  method(): { [K in keyof T]: number } {
    return null!;
  }
}
interface Holder<T, K extends keyof T> {
  one: { [P in K]: string };
}
declare const box: Box<ReadonlyPoint & Point>;
declare const boxOfMutable: Box<Point & PointAgain>;
declare const holder: Holder<ReadonlyPoint & Point, 'x'>;
const u = box.mapped as { readonly x: string };
const v = box.mapped as { x: string };
const w = box.indexed as { readonly x: number };
const x = box.indexed as { x: number };
const y = box.method() as { readonly x: number };
const z = box.method() as { x: number };
const aa = boxOfMutable.mapped as { readonly x: string };
const ab = boxOfMutable.mapped as { x: string };
const ac = holder.one as { readonly x: string };
const ad = holder.one as { x: string };

// A union: a mapped type for each member.
declare const either: (ReadonlyPoint & Point) | (Point & PointAgain & { y: 1 });
const ae = mapText(either) as { readonly x: string } | { x: string; y: string };
const af = mapText(either) as { x: string } | { x: string; y: string };

// The type parameter that is not known yet, and one with a constraint.
function open<T extends ReadonlyPoint & Point>(value: T) {
  const own = mapText(value) as { readonly x: string };
  const other = mapText(value) as { x: string };
  return [own, other] as const;
}

export { a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t, u, v, w, x, y, z };
export { aa, ab, ac, ad, ae, af, open };
