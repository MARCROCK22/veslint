declare const a: any, b: any, c: any;
const one = a ? b : c;
const two = a ? b : c ? a : b;
const three = (a ? b : c) as string;
const four = `${a ? b : c}`;
enum E {
  A = 1 ? 2 : 3,
}
class C {
  @(a ? b : c) field = a ? b : c;
  constructor(private x = a ? b : c) {}
}
// Not reported: a type is not an expression.
type T<X> = X extends string ? 1 : 2;
function optional(x?: number) {
  if (x) {
    return a;
  } else {
    return b;
  }
}
export { one, two, three, four, E, C, T, optional };
