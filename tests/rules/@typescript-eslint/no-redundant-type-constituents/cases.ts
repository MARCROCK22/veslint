enum Color {
  Red = 'red',
}
type Letters = 'a' | 'b';
type Bool = boolean;
type Err = Missing;
type Reversed = 'b' | 'a';
type AnyAlias = any;
type UnknownAlias = unknown;
type NeverAlias = never;
type Template = `a${string}`;
type BigOne = 1n;

// Unions: top and bottom types.
type A = any | string;
type B = unknown | string;
type C = never | string;
type D = Missing | string;
type E = Err | string;
type F = Array<any | number>;
// `never` in a return type is allowed.
declare function returns(): never | string;
type Fn = () => never | string;
interface WithMethod {
  method(): never | string;
}
declare function parameter(value: never | string): void;
const arrow = (): (never | string) => 'x';
class Holder {
  get value(): never | string {
    return 'x';
  }
}
declare function isText(value: unknown): value is never | string;

// Unions: literals overridden by their primitive.
type G = 'a' | string;
type H = 1 | number | 2n | bigint | true | boolean;
type I = 'a' | 'b' | string;
type J = Letters | string;
type K = `a${string}` | string;
type L = `abc` | string;
type M = -1 | number;
type N = Bool | false;
type O = 0x10 | 1.50 | number;
type P = 'a"b' | string;
type Q = (any | string) | number;
type R = ('a' | 1) | string | number;
type AG = Reversed | string;
type AH = AnyAlias | UnknownAlias | NeverAlias | string;
type AI = Template | BigOne | -1n | bigint | string;
type AJ = never | never;
// Not redundant.
type S = string | number;
type T = Color.Red | string;
type U = 'a' | 1;

// Intersections.
type V = string & 'a';
type W = any & string;
type X = never & string;
type Y = unknown & string;
type Z = Letters & string;
type AA = (1 | 'a') & number & string;
type AB = number & 1;
type AC = { a: 1 } & string;
type AD = boolean & true;
type AE = Missing & string;
type AF = (string | number) & string;
type AK = Reversed & string;
type AL = UnknownAlias & NeverAlias & AnyAlias;

export type { A, B, C, D, E, F, Fn, WithMethod, G, H, I, J, K, L, M, N, O, P, Q, R, S, T, U };
export type { V, W, X, Y, Z, AA, AB, AC, AD, AE, AF, AG, AH, AI, AJ, AK, AL };
export { returns, parameter, arrow, Holder, isText };

// typescript-eslint 8.77: arrays and tuples of the same element.
type Tuple1 = string[] | [string];
type Tuple2 = [string, string] | string[] | [] | [number] | [string, number];
type Tuple3 = string[] & [string];
type Tuple4 = readonly string[] | [string] | readonly [string];
type Tuple5 = string[] | readonly [string];
type Tuple6 = (string[] | [string]) | [string, string];
type Tuple7 = Array<string> | [a: string, b?: string] | [...string[]] | [string, ...string[]];
type Tuple8 = (string | undefined)[] | [string?] | [undefined, string | undefined];
type Tuple9 = string[] | string[] | [string];
type StringTuple = [string];
type StringArray = string[];
type Tuple10 = StringArray | StringTuple;
type Tuple11 = string[] & [string] & [string, string] & readonly string[];
type Tuple12 = number[] | [1] | [1, 2];
type Tuple13 = 'a'[] | ['a'] | string[] | any[] | [any] | unknown[];
type Tuple14<T> = T[] | [T] | [T, T] | [NonNullable<T>];
type InConstraint<T extends string[] | [string], U extends { a: string[] | [string] } = { a: string[] | [string] }> = [T, U];
type DefaultOnly<T = string[] | [string]> = T;
type InInfer<T> = T extends (infer U extends string[] | [string]) ? U : string[] | [string];
type InMappedKey = { [K in 'a' as (string[] | [string])['length'] extends number ? K : never]: string[] | [string] };
function tuples<const T extends unknown[] | []>(a: T, b: unknown[] | []): string[] | [string] { return [...a, ...b] as string[]; }
export type { Tuple1, Tuple2, Tuple3, Tuple4, Tuple5, Tuple6, Tuple7, Tuple8, Tuple9, Tuple10, Tuple11, Tuple12, Tuple13 };
export type { Tuple14, InConstraint, DefaultOnly, InInfer, InMappedKey };
export { tuples };

// Strings with half of a surrogate pair.
export type Half1 = string | '\ud83d';
export type Half2 = '\ude00\n"\\' | string | 'a\uD83D\uDE00\u0001';
