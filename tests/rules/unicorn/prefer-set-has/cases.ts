export {};
declare const text: string;
declare const iterator: Iterator<string>;

// One use inside a loop or a function
const plain = ['a', 'é😀'];
function isPlain(value: string) {
	return plain.includes(value);
}
const inLoop = ['a'];
for (const value of text) {
	inLoop.includes(value);
}
const inWhile = ['a'];
while (inWhile.includes(text)) {}
const inDo = ['a'];
do {} while (inDo.includes(text));
const inForIn = ['a'];
for (const key in {a: 1}) inForIn.includes(key);
const inFor = ['a'];
for (let i = 0; i < 3; i++) inFor.includes(text);
const inMethod = ['a'];
class Holder {
	#own = ['b'];
	is(value: string) {
		return inMethod.includes(value) || this.#own.includes(value);
	}
}

// One use that runs once
const once = ['a'];
once.includes(text);
// Two uses
const twice = ['a'];
twice.includes(text);
twice.includes('b');

// The arrays
const callArray = Array(1, 2);
const isCallArray = (value: number) => callArray.includes(value);
const newArray = new Array<string>();
const isNewArray = (value: string) => newArray.includes(value);
const from = Array.from(text);
const isFrom = (value: string) => from.includes(value);
const of_ = Array.of('a');
const isOf = (value: string) => of_.includes(value);
const split = text.split(',');
const isSplit = (value: string) => split.includes(value);
const mapped = split.map(x => x.trim()) /* after */;
const isMapped = (value: string) => mapped.includes(value);
const toArray = (iterator as any).toArray();
const isToArray = (value: string) => toArray.includes(value);
const sliced = ['a', 'b'].slice(1);
const isSliced = (value: string) => sliced.includes(value);
const concatenated = plain.concat(['b']);
const isConcatenated = (value: string) => concatenated.includes(value);
const chained = (plain as string[]).slice().concat(['c']);
const isChained = (value: string) => chained.includes(value);
const maybeText = text.slice(1);
const isMaybeText = (value: string) => maybeText.includes(value);
const optional = text?.split(',');
const isOptional = (value: string) => optional.includes(value);
const wrapped = (['a', 'b'] as string[]);
const isWrapped = (value: string) => wrapped.includes(value);
const constant = ['a'] as const;
const isConstant = (value: 'a') => constant.includes(value);
const parenthesized = (['a']);
const isParenthesized = (value: string) => parenthesized.includes(value);

// The annotations
const typed: string[] = ['a'];
const isTyped = (value: string) => typed.includes(value);
const readonly_: readonly string[] = ['a'];
const isReadonly = (value: string) => readonly_.includes(value);
const generic: Array<string | number> = ['a'];
const isGeneric = (value: string) => generic.includes(value);
const readonlyGeneric: ReadonlyArray<Record<string, 'é'>> = [];
const isReadonlyGeneric = (value: any) => readonlyGeneric.includes(value);
const commented: /* a */ string /* b */[] = ['a'];
const isCommented = (value: string) => commented.includes(value);
const commentedGeneric: Array/* a */<string> = ['a'];
const isCommentedGeneric = (value: string) => commentedGeneric.includes(value);
const commentedInside: Array<string /* a */> = ['a'];
const isCommentedInside = (value: string) => commentedInside.includes(value);
const tuple: [string] = ['a'];
const isTuple = (value: string) => tuple.includes(value);
const union: string[] | number[] = ['a'];
const isUnion = (value: any) => union.includes(value as never);
const qualified: globalThis.Array<string> = ['a'];
const isQualified = (value: string) => qualified.includes(value);
const any: any = ['a'];
const isAny = (value: string) => any.includes(value);

// Other uses
const lengths = [1, 1n, '1', NaN, undefined, null];
const isLength = (value: any) => lengths.includes(value) && lengths.length > 0;
const repeated = [1, 1];
const isRepeated = (value: any) => repeated.includes(value) && repeated.length > 0;
const negativeZero = [-0, 1];
const isNegativeZero = (value: any) => negativeZero.includes(value) && negativeZero.length > 0;
const hole = [, 1];
const isHole = (value: any) => hole.includes(value) && hole.length > 0;
const objects = [{}, 1];
const isObject = (value: any) => objects.includes(value) && objects.length > 0;
const written = ['a'];
written.length = 0;
const isWritten = (value: any) => written.includes(value);
const iterated = ['a', 'b'];
const isIterated = (value: any) => iterated.includes(value);
for (const value of iterated) console.log(value);
console.log([...iterated], ...iterated, new Set([...iterated]));
iterated.forEach(value => console.log(value));
const spreadObject = ['a', 'b'];
const isSpreadObject = (value: any) => spreadObject.includes(value);
console.log({...spreadObject});
const forEachIndex = ['a', 'b'];
const isForEachIndex = (value: any) => forEachIndex.includes(value);
forEachIndex.forEach((value, index) => console.log(value, index));
const passed = ['a', 'b'];
const isPassed = (value: any) => passed.includes(value);
console.log(passed);
const second = ['a', 'b'];
const isSecond = (value: any) => second.includes(value, 1);
const optionalCall = ['a', 'b'];
const isOptionalCall = (value: any) => optionalCall?.includes(value);
const wrappedUse = ['a', 'b'];
const isWrappedUse = (value: any) => (wrappedUse as string[]).includes(value) || wrappedUse!.includes(value);
const typeUse = ['a', 'b'];
type TypeUse = typeof typeUse;
const isTypeUse = (value: any) => typeUse.includes(value);

// Declarations
export const exported = ['a'];
const isExported = (value: string) => exported.includes(value);
const exportedLater = ['a'];
const isExportedLater = (value: string) => exportedLater.includes(value);
export {exportedLater};
let assigned = ['a'];
assigned = [];
const isAssigned = (value: string) => assigned.includes(value);
var twiceDeclared = ['a'];
var twiceDeclared = ['b'];
const isTwiceDeclared = (value: string) => twiceDeclared.includes(value);
const [destructured] = [['a']];
const isDestructured = (value: string) => destructured.includes(value);
let empty: string[];
for (const inHead = ['a']; inHead.includes(text);) {}
function local(value: string) {
	const values = ['a'];
	return () => values.includes(value);
}
