type Other = string[];
type A = 1;
type B = 2;
export type One = { a: string } | Other;
export type Two = A | { a: string } | B;
export type Three = { a: 'ñ 😀' } | A | { b: string } | B;
export type Four = | { a: string } | A;
export type Five =
  | { a: string }
  | A
  | null
  | { b: string }
  | undefined
  | B;
export type Six = ({ a: string }) | ((A)) | (() => void) | (new () => B);
export type Seven = { a: string } | (A & B) | (A | B);
export type Eight = { a: string } | A & B | Other;
export type Nine = ({ a: { b: number } | A } | B)[] | A;
export type Ten = { a: { b: number } | A } | B;
export type Eleven = { a: string } | keyof Other | Other[number] | `a${A}` | typeof globalThis;
export type Twelve = { [K in A]: string } | A;
export type Thirteen = A | { a: string } | null | undefined;
export type Fourteen = {} | A;

// Comments.
export type Fifteen = { a: string /* in */ } | (/* in */ A);
export type Sixteen = { a: string } | /* out */ A;
export type Seventeen = /* out */ { a: string } | A;
export type Eighteen = { a: string } | A /* out */;
export type Nineteen =
  // out
  | { a: string }
  | A;
export type Twenty = { a: string } | A; // after
export type TwentyOne = /* out */ ({ a: string } | A);

export function f(x: { a: string } | A, y?: { a: string } | A): { a: string } | A {
  const z = x as { a: string } | A;
  type Local<T extends { a: string } | A = { a: string } | A> = T | { b: string } | B;
  let w: Array<{ a: string } | A> | undefined;
  return (y ?? z ?? w) as Local & A;
}
export interface Shape { a: { a: string } | A; f(x: { a: string } | A): void }
