export {};
declare const source: Record<string, number>;
declare const key: string;
declare function use(...values: unknown[]): any;

const read = Object.fromEntries(Object.entries(source));
use(read.a, read['b-c'], read['é😀'], read[`d`], (read).e, read.a + 1);
const written = Object.fromEntries([['a', 1], ['b', 2]]);
written.a = 3;
written['b'] = (use(), 4);
written.c = written.a;
delete written.b;
const deleted = Object.fromEntries([['a', 1]]);
delete(deleted).a;
use()
delete (deleted).b
const methods = Object.fromEntries([[`a`, 1]]);
use(Object.keys(methods), Object.values(methods), Object.entries(methods), Object.hasOwn(methods, 'a'), Object.hasOwn(methods, "it's"));
use()
Object.keys(methods).forEach(use)
use()
Object.values((methods))
const commented = Object.fromEntries([['a', /* kept */ 1]]);
use(commented.a);
const commentedUse = Object.fromEntries([['a', 1]]);
use(commentedUse/* a */.a);
const commentedCallee = Object/* a */.fromEntries([['a', 1]]);
use(commentedCallee.a);
const parenthesized = (Object.fromEntries)([['a', 1]]);
use(parenthesized.a);
const nested = Object.fromEntries([['a', 1]]);
nested.a = nested.b;
const nestedTwice = Object.fromEntries([['a', 1]]);
use(Object.hasOwn(nestedTwice, 'a') ? nestedTwice.a : 1);
const deep = Object.fromEntries([['a', {b: 1}]]);
use(deep.a.b, deep.a.b++, deep.a.b = 1);
deep.a.b = 2;

// Uses without an equivalent
const alone = Object.fromEntries([['a', 1]]);
const passed = Object.fromEntries([['a', 1]]);
use(passed);
const updated = Object.fromEntries([['a', 1]]);
updated.a++;
const compound = Object.fromEntries([['a', 1]]);
compound.a += 1;
const usedAssignment = Object.fromEntries([['a', 1]]);
use(usedAssignment.a = 1);
const usedDelete = Object.fromEntries([['a', 1]]);
use(delete usedDelete.a);
const called = Object.fromEntries([['a', use]]);
called.a();
const constructed = Object.fromEntries([['a', Date]]);
new constructed.a();
const constructedDeep = Object.fromEntries([['a', {b: Date}]]);
new constructedDeep.a.b();
const constructedWrapped = Object.fromEntries([['a', {b: Date}]]);
new (constructedWrapped.a as any).b();
const tagged = Object.fromEntries([['a', String.raw]]);
tagged.a`b`;
const optional = Object.fromEntries([['a', {b: 1}]]);
use(optional?.a, optional.a?.b);
const inherited = Object.fromEntries([['a', 1]]);
use(inherited.toString);
const index = Object.fromEntries([['a', 1]]);
use(index[0]);
const bigIndex = Object.fromEntries([['a', 1]]);
use(bigIndex[4294967295], bigIndex['01'], bigIndex['-1']);
const maximumIndex = Object.fromEntries([['a', 1]]);
use(maximumIndex[4294967294]);
const dynamic = Object.fromEntries([['a', 1]]);
use(dynamic[key]);
const constantKey = 'k';
const constant = Object.fromEntries([['a', 1]]);
use(constant[constantKey]);
const wrapped = Object.fromEntries([['a', 1]]);
use(wrapped.a as number, wrapped.a!);
const wrappedObject = Object.fromEntries([['a', 1]]);
use((wrappedObject as any).a);
const destructuring = Object.fromEntries([['a', 1]]);
[destructuring.a] = [1];
const defaultValue = Object.fromEntries([['a', 1]]);
const {x = defaultValue.a} = {x: 1};
const loopTarget = Object.fromEntries([['a', 1]]);
for (loopTarget.a of [1]) {}
const loopTargetIn = Object.fromEntries([['a', 'a']]);
for (loopTargetIn.a in {}) {}
const spread = Object.fromEntries([['a', 1]]);
use({...spread});
const shorthand = Object.fromEntries([['a', 1]]);
use({shorthand});
const typeUse = Object.fromEntries([['a', 1]]);
type TypeUse = typeof typeUse;
use(typeUse.a);
const hasOwnDynamic = Object.fromEntries([['a', 1]]);
use(Object.hasOwn(hasOwnDynamic, key));
const second = Object.fromEntries([['a', 1]]);
use(Object.hasOwn(source, second.a));
const assigned = Object.fromEntries([['a', 1]]);
use(Object.assign(assigned, {}));

// Other declarations
let mutable = Object.fromEntries([['a', 1]]);
use(mutable.a);
const typed: Record<string, number> = Object.fromEntries([['a', 1]]);
use(typed.a);
export const exported = Object.fromEntries([['a', 1]]);
use(exported.a);
const typeArguments = Object.fromEntries<number>([['a', 1]]);
use(typeArguments.a);
const asserted = Object.fromEntries([['a', 1]]) as any;
use(asserted.a);
const {a} = Object.fromEntries([['a', 1]]);
const dynamicEntries = Object.fromEntries([[key, 1]]);
use(dynamicEntries.a);
const indexEntries = Object.fromEntries([['1', 1]]);
use(indexEntries.a);
const spreadEntries = Object.fromEntries([...Object.entries(source)]);
use(spreadEntries.a);
const emptyEntries = Object.fromEntries([]);
use((emptyEntries as any).a);
const shortEntries = Object.fromEntries([['a']] as any);
use(shortEntries.a);
const mappedEntries = Object.fromEntries(Object.entries(source).map(([k, v]) => [k, v]));
use(mappedEntries.a);
const optionalCall = Object.fromEntries?.([['a', 1]]);
use(optionalCall.a);
function local(Map: unknown) {
	const result = Object.fromEntries([['a', 1]]);
	return result.a;
}
function localObject() {
	const Object = {fromEntries: (entries: any) => entries};
	const result = Object.fromEntries([['a', 1]]);
	return result.a;
}
function returned() {
	const result = Object.fromEntries(Object.entries(source));
	return result.a;
}
