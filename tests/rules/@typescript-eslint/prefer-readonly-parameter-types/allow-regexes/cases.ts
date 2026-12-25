// Regular expressions in `allow`, for types and for the names of aliases.
interface LooseInterface { a: string }
interface Strict { a: string }
interface Named { a: string }
interface NamedNot { a: string }
type LooseUnion = { a: string } | { b: string };
type TupleAlias = [string, number];
type ArrayAlias<T> = T[];
type Other = [string, number];
export function loose(a: LooseInterface, b: LooseUnion) { return [a, b]; }
export function strict(a: Strict, b: NamedNot, c: Other) { return [a, b, c]; }
export function aliases(a: TupleAlias, b: ArrayAlias<string>, c: Named) { return [a, b, c]; }
export function lib(a: Map<string, string>, b: Set<string>, c: WeakMap<object, string>, d: Date) { return [a, b, c, d]; }
export function inside(a: { readonly b: LooseInterface; readonly c: Strict }, b: readonly LooseInterface[], c: readonly Strict[]) {
  return [a, b, c];
}
type Mapped<T> = { readonly [K in keyof T]: T[K] };
type Mutable<T> = { -readonly [K in keyof T]: T[K] };
export function mapped(a: Mapped<Strict>, b: Mutable<Mapped<Strict>>, c: Readonly<Strict>, d: Mapped<string[]>) {
  return [a, b, c, d];
}
export type { Named };
