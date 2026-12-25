enum Numbers { Zero, One, Two }
enum Truthy { One = 1, Two }
enum Strings { Empty = '', Some = 'some' }
enum TruthyStrings { A = 'a', B = 'b' }
enum Mixed { Zero, Some = 'some' }
enum TruthyMixed { One = 1, Some = 'some' }
enum MixedEmpty { One = 1, Empty = '' }
enum Computed { A = 'abc'.length, B }
enum Single { Only }
declare const cond: boolean;
declare const numbers: Numbers;
declare const truthy: Truthy;
declare const strings: Strings;
declare const truthyStrings: TruthyStrings;
declare const mixed: Mixed;
declare const truthyMixed: TruthyMixed;
declare const mixedEmpty: MixedEmpty;
declare const computed: Computed;
declare const single: Single;
declare const member: Numbers.One;
declare const nullable: Numbers | null;
declare const nullableStrings: Strings | undefined;
declare const nullableMixed: Mixed | null | undefined;
declare const withNumber: Numbers | 5;
declare const withString: Strings | string;
declare const withLiteral: Strings | 'other';
declare const withBoolean: Numbers | boolean;
declare const withObject: Numbers | { a: string };
declare const twoEnums: Numbers | Strings;
declare const numberAndString: Numbers | 'x';
declare const branded: Numbers & { brand: true };
declare const nullableWithNumber: Numbers | number | null;
declare const nullableWithString: Strings | 'x' | undefined;
if (numbers) {}
if (truthy) {}
if (strings) {}
if (truthyStrings) {}
if (mixed) {}
if (truthyMixed) {}
if (mixedEmpty) {}
if (computed) {}
if (single) {}
if (member) {}
if (!numbers) {}
if (!strings) {}
while (mixed) {}
if (nullable) {}
if (nullableStrings) {}
if (nullableMixed) {}
if (withNumber) {}
if (withString) {}
if (withLiteral) {}
if (withBoolean) {}
if (withObject) {}
if (twoEnums) {}
if (numberAndString) {}
if (branded) {}
if (nullableWithNumber) {}
if (nullableWithString) {}
if (Numbers.One) {}
export const logical = [numbers && cond, strings || cond, cond && numbers, nullable && cond];
export const ternary = [numbers ? 1 : 2, strings ? 1 : 2, nullableStrings ? 1 : 2];
export function generic<T extends Numbers, U extends Numbers | null>(t: T, u: U) {
  return [t ? 1 : 2, u ? 1 : 2];
}
export const filtered = [numbers].filter(x => x);
