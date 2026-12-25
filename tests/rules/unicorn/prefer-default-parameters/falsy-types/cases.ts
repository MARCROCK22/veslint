// Whether a logical OR can replace a falsy value of the type, and whether a nullish one can take null:
// what isTypeAssignableTo says of `false`, `0`, `''`, `0n`, `object` and `{} | undefined`.
export {};
enum Numbers { Zero, One }
enum Ones { One = 1, Two }
enum Texts { Empty = '', Full = 'a' }
enum Fulls { A = 'a', B = 'b' }
type Branded = string & { readonly brand: 'x' };
type BrandedNumber = 1 & { readonly brand: 'x' };
interface Empty {}
interface WithLength { readonly length: number }
interface WithToFixed { toFixed(digits?: number): string }
interface WithValueOf { valueOf(): boolean }
interface WithBigint { toLocaleString(): string; valueOf(): bigint }
declare const numbers: Numbers.One;
declare const branded: Branded;
declare const brandedNumber: BrandedNumber;

// Enums
export const enumNumbers = (value?: Numbers) => value || Numbers.One;
export const enumOnes = (value?: Ones) => value || Ones.One;
export const enumTexts = (value?: Texts) => value || Texts.Full;
export const enumFulls = (value?: Fulls) => value || Fulls.A;
export const enumMember = (value?: Numbers.One) => value || numbers;
export const enumEmpty = (value?: Texts.Empty | 'x') => value || 'x';

// Object types the primitives are assignable to
export const emptyType = (value?: {}) => value || [];
export const emptyInterface = (value?: Empty) => value || [];
export const objectInterface = (value?: Object) => value || [];
export const booleanInterface = (value?: Boolean) => value || Boolean;
export const withLength = (value?: WithLength) => value || [];
export const withToFixed = (value?: WithToFixed) => value || { toFixed: () => '' };
export const withValueOf = (value?: WithValueOf) => value || { valueOf: () => true };
export const withBigint = (value?: WithBigint) => value || { valueOf: () => 1n };
export const nonPrimitive = (value?: object) => value || [];
export const array = (value?: number[]) => value || [1];
export const callable = (value?: () => void) => value || (() => {});

// Template literals and the string mappings
export const startsWith = (value?: `a${string}`) => value || 'ab';
export const endsWith = (value?: `${string}a`) => value || 'ba';
export const onlyPlaceholders = (value?: `${number}${string}`) => value || '1a';
export const onlyNumber = (value?: `${number}`) => value || '1';
export const onlyBigint = (value?: `${bigint}`) => value || '1';
export const withBraces = (value?: `${'{' | '}'}${string}`) => value || '{';
export const spaces = (value?: `${string} ${string}`) => value || ' ';
export const upper = (value?: Uppercase<string>) => value || 'A';
export const lower = (value?: `x${Lowercase<string>}`) => value || 'xa';
export const optionalPart = (value?: `${'' | 'a'}${string}`) => value || 'a';

// Intersections, symbols and literals
export const brand = (value?: Branded) => value || branded;
export const brandNumber = (value?: BrandedNumber) => value || brandedNumber;
export const symbols = (value?: symbol) => value || Symbol.iterator;
export const uniqueSymbol = (value?: typeof Symbol.iterator) => value || Symbol.iterator;
export const falseOnly = (value?: false) => value || false;
export const trueOnly = (value?: true) => value || true;
export const negativeZero = (value?: -0) => value || -0;
export const zeroBigint = (value?: 0n | 1n) => value || 1n;
export const negativeBigint = (value?: -1n) => value || -1n;
export const neverType = (value?: never) => value || 1;
export const mixed = (value?: 'a' | 1 | true) => value || 'a';
export const mixedObject = (value?: 'a' | { a: 1 }) => value || 'a';

// Type parameters
export const generic = <T>(fallback: T, value?: T) => value || fallback;
export const genericUnknown = <T extends unknown>(fallback: T, value?: T) => value ?? fallback;
export const genericObject = <T extends object>(fallback: T, value?: T) => value || fallback;
export const genericEmpty = <T extends {}>(fallback: T, value?: T) => value || fallback;
export const genericNullish = <T extends {}>(fallback: T, value?: T) => value ?? fallback;
export const genericNull = <T extends {} | null>(fallback: T, value?: T) => value ?? fallback;
export const genericUndefined = <T extends {} | undefined>(fallback: T, value?: T) => value ?? fallback;
export const genericLiteral = <T extends 'a' | 'b'>(fallback: T, value?: T) => value || fallback;
export const genericFalsy = <T extends 'a' | ''>(fallback: T, value?: T) => value || fallback;
export const genericKeys = <T extends object>(fallback: keyof T, value?: keyof T) => value || fallback;
export const genericIndexed = <T extends { a: string }>(fallback: T['a'], value?: T['a']) => value || fallback;
export const genericIndexedNullish = <T extends object, K extends keyof T>(fallback: T[K], value?: T[K]) => value ?? fallback;
type OneOrTwo<T> = T extends string ? 1 : 2;
export const genericConditional = <T>(fallback: OneOrTwo<T>, value?: OneOrTwo<T>) => value || fallback;
export const genericConditionalNullish = <T>(fallback: T extends string ? 1 : null, value?: T extends string ? 1 : null) => value ?? fallback;
export const genericNonNullable = <T>(fallback: NonNullable<T>, value?: NonNullable<T>) => value ?? fallback;
export const genericNonNullableOr = <T>(fallback: NonNullable<T>, value?: NonNullable<T>) => value || fallback;
export const genericTemplate = <T extends string>(fallback: `a${T}`, value?: `a${T}`) => value || fallback;
export const genericTemplateOnly = <T extends string>(fallback: `${T}`, value?: `${T}`) => value || fallback;

// Destructured variables
declare const options: {
	readonly text?: `a${string}`; readonly one?: Ones; readonly empty?: Texts; readonly object?: object; readonly any?: {};
	readonly literal?: 'a' | 'b'; readonly zero?: 0 | 1;
};
export function destructured() {
	const { text, one, empty, object, any, literal, zero } = options;
	return [text || 'ab', one || Ones.One, empty || Texts.Full, object || [], any || [], literal || 'a', zero || 1];
}
export function destructuredParameter({ text, one, literal }: typeof options) {
	return [text || 'ab', one || Ones.One, literal || 'a'];
}
