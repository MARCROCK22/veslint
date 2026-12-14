// import-x/namespace in JSX.
import * as ns from '../lib/esm.mjs';
import { deep } from '../lib/esm.mjs';

function shadowed(ns: any) {
	return <ns.missing />;
}
export const a = <ns.value />;
export const b = <ns.missing prop={ns.missing}>text</ns.missing>;
export const c = <ns.deep.missing />;
export const d = <deep.missing />;
export const e = <deep.inner />;
export { shadowed };
