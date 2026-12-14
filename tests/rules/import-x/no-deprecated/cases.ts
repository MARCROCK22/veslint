// import-x/no-deprecated: the imported names with a `@deprecated` comment.
import main, { old, fine, bare, Klass, one, two, line, local, renamed, deep } from './lib/esm.mjs';
import * as ns from './lib/esm.mjs';
import { a } from './lib/module.mjs';
import './lib/module.mjs';
import { old as again, fineAgain, inner, other } from './lib/from.mjs';
import { a as broken } from './lib/broken.mjs';
import { b } from './lib/absent.mjs';
import { default as def } from './lib/esm.mjs';
import type { old as oldType } from './lib/esm.mjs';

old();
console.log(main, fine, bare, new Klass(), one, two, line, local, renamed, again, fineAgain, inner, other);
console.log(ns.old(), ns.fine, ns.bare, ns['old'], ns.deep.inner, ns.deep.other, ns.deep.deeper.last, ns.default);
console.log(deep.inner, deep.deeper.last, deep['inner'], deep.missing, a, broken, b, def);
console.log({ old, fine: old, old: fine }, fine.old, old.fine, `${old}`);
let typed: typeof old | oldType | typeof ns.old;
function shadowed(old: number, ns: any) {
	return old + ns.old;
}
export { old, old as exported };
export { old as from } from './lib/esm.mjs';
export default old;
old: for (;;) break old;
console.log(typed!, shadowed);
