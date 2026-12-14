// import-x/no-mutable-exports: exported variables do not change.
export let a = 1;
export var b = 2, c = 3;
export const d = 4;
let e = 5, f = 6;
var g = 7;
export { e, g as h };
export { f };
export default e;
export function i() { let e = 1; return e; }
var g = 8;
export declare let j: number;
export { k } from './k';
namespace N {
  let l = 1;
  export { l };
  export let m = l;
}
export { N };
for (var n of []) {}
export { n };
