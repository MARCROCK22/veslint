type Deep = { a: { c: 1; d: 2 }; b: 1 };
type Shallow = { a: { c: 1; d: 2; bbbb: 3 }; b: 1 };
const shallow: { a: 1; b: 2 } = null!;
interface I {
  // keep
  prop: { b: 1; a: { d: 1; c: 2 } };
  shallow: { a1: 1; a10: 2 };
}
class C {
  // keep
  prop: { b: 1; a: 2 } = null!;
  'shallow': { a: 1; b: 2 } = null!;
  #shallow: { b: 1; a: 2 } = null!;
}
// keep
let kept: { b: 1; a: 2 };
// keep
export let exported: { b: 1; a: 2 };
type Numbers = { 1: 1; 2: 2 };
type Other = { b: 1; a: 2 };
function f(p: { b: 1; a: 2 }) {}
