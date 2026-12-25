/* global fromComment, written:writable, off:off */
import imported, { named as renamed } from './a';
import type { OnlyType } from './b';
import * as all from './c';
import required = require('./d');
// Reported: values nothing declares.
missing;
missing.property;
missing();
new Missing();
missing = 1;
missing++;
[missing, ...missing2] = [];
({ missing, a: missing2, b: missing3 = missing4 } = {} as any);
for (missing of [missing2]) {}
for (missing in missing2) {}
const shorthand = { missing, other: missing, [missing]: 1 };
`${missing}`;
missing`x`;
missing as any;
missing!;
<any>missing;
missing satisfies unknown;
missing?.a;
off;
fromExportOnly;
export { missing, missing as other };
window;
document.title;
process;
require('x');
module.exports;
console.log(1);
setTimeout(() => {});
// Reported: a type nothing declares, and the values that are only types.
let type: Missing;
let generic: Array<Missing<string>>;
let qualified: Missing.Inner;
type Query = typeof missing;
type Import = typeof import('./a');
HTMLElement;
PropertyKey;
OnlyType;
interface I extends Missing {}
class C extends Missing<Missing2> implements Missing3 {
  @missing field: Missing4 = missing;
  @missing() method(@missing a: Missing5): asserts a is Missing6 {}
  [missing]: 1;
  constructor(private p: Missing7 = missing) {
    super();
  }
}
enum E {
  A = missing,
  B = A,
  C = E.A,
}
namespace N {
  export const x = missing;
  export const y = x;
}
import alias = Missing.Inner;
import alias2 = N.x;
function generics<T extends Missing, U = T>(this: Missing2, a: T): a is Missing3 {
  return a as U;
}
type Mapped<T> = { [K in keyof T]: T[K] | Missing };
type Conditional<T> = T extends infer U ? U : Missing extends V ? V : 1;
type Template = `${Missing}`;
declare const unique: unique symbol;
// Not reported: declared by the file, a comment, the ecmaVersion or a lib.
imported;
renamed;
all;
required;
fromComment;
written = 1;
Object;
Promise;
globalThis;
undefined;
Symbol.iterator;
Intl;
WeakRef;
let element: HTMLElement;
let record: Record<PropertyKey, Partial<OnlyType>>;
let query: typeof document;
typeof missing;
typeof missing === 'undefined';
typeof (missing);
hoisted();
function hoisted() {
  arguments;
  new.target;
}
import.meta;
label: for (;;) {
  break label;
}
declare global {
  interface Window {}
  var ambient: number;
}
ambient;
declare module 'x' {
  const inside: Missing;
}
// Reported: the operand of typeof is not only the name.
typeof missing.a;
typeof missing!;
typeof (missing as any);
/* eslint-disable-next-line no-undef */
missing;
export { shorthand, type, generic, qualified, Query, Import, I, C, E, N, alias, alias2, generics, Mapped, Conditional, Template, unique, element, record, query };
export default missing;
