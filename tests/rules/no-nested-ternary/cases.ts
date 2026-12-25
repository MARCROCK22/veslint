declare const a: any, b: any, c: any, d: any, e: any;
// Reported.
const one = a ? b : c ? d : e;
const two = a ? (b ? c : d) : e;
const three = a ? (b ? c : d) : ((c ? d : e));
const four = a ? b : c ? d : e ? a : b;
function* five() {
  return a ? b : yield* c ? d : e;
}
// Not reported: in the test, or inside something else.
const six = (a ? b : c) ? d : e;
const seven = a ? (b ? c : d) as any : e;
const eight = a ? (b ? c : d)! : <any>(b ? c : d);
const nine = a ? (b ? c : d) satisfies unknown : e;
const ten = a ? [b ? c : d] : { x: b ? c : d };
const eleven = a ? () => (b ? c : d) : e;
const twelve = a ? !(b ? c : d) : e;
type Nested<T> = T extends string ? (T extends 'a' ? 1 : 2) : T extends number ? 3 : 4;
export { one, two, three, four, five, six, seven, eight, nine, ten, eleven, twelve, Nested };
