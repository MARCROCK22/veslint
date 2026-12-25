// import-x/namespace: members of an imported namespace.
import * as ns from './lib/esm.mjs';
import * as empty from './lib/empty.mjs';
import * as side from './lib/side.mjs';
import * as broken from './lib/broken.mjs';
import * as star from './lib/star.mjs';
import * as types from './lib/types.js';
import * as common from './lib/common.cjs';
import * as absent from './lib/absent.mjs';
import { deep, deep as renamed, value } from './lib/esm.mjs';
import type * as typeNs from './lib/esm.mjs';

console.log(ns.value, ns.missing, ns.fn(), ns.missing(), ns?.missing, ns!.missing);
console.log(ns.deep.inner, ns.deep.missing, ns.deep.deeper.last, ns.deep.deeper.missing.more);
console.log(ns.deep.deeper.back.value, ns.deep.deeper.back.missing, ns.value.anything, ns.unknown.anything);
console.log(ns['value'], ns['missing'], ns[value], ns.deep['inner'], ns.deep[value].x, ns.value[0]);
console.log(deep.inner, deep.missing, renamed.missing, deep.deeper.missing, value.missing);
console.log(empty.a, side.a, broken.a, star.inner, star.anything, common.a, common.b, absent.a, ns.default);
ns.value = 1;
ns.missing = 2;
ns.deep.inner = 3;
ns.value += 1;
ns.value++;
delete ns.value;
(ns.value as number) = 1;
[ns.value] = [1];

const { value: v1, missing: m1, deep: { inner, missing: m2, deeper: { last, missing: m3 } } } = ns;
const { ['value']: computed, 'value': text, ...rest } = ns;
const { deep: withDefault = {} } = ns;
const { missing: wrapped } = ns as any;
const [first] = ns as any;
let { missing: fromDeep } = deep;
var plain = ns;

function shadowed(ns: any, deep: any) {
	const { missing } = ns;
	return [ns.missing, deep.missing, missing];
}
function hoisted() {
	return ns.missing;
}
class A implements types.Options, types.Missing, ns.Missing {
	[key: string]: unknown;
	@ns.missing decorated = 1;
}
interface B extends types.Handler, types.NotDoc, ns.deep.Missing {}
interface C extends star.Anything, common.Anything {}
class D extends ns.Missing {}
let typed: ns.Missing | typeof ns.missing | typeNs.Missing;
console.log(v1, m1, inner, m2, last, m3, computed, text, rest, withDefault, wrapped, first, fromDeep, plain);
console.log(shadowed, hoisted, A, D, typed!);
export { B, C };
// A default wraps the pattern, and a computed key reads what nobody knows (4.20.4).
const { deep: { inner: inner2, missing: m4 } = {} as any, deep: { deeper: { missing: m5 } = {} as any } } = ns;
const { [value]: byValue, deep: { ['inner']: byText, [`inner`]: byTemplate } } = ns;
console.log(inner2, m4, m5, byValue, byText, byTemplate, ns.deep.deeper[value], ns.deep['deeper'].last);
