let a: any, b: any, c: any;
// Reported.
const one = (a = b);
let two = a = b, three = ((a = b));
var four: number = a = b = c;
a = b = c;
a = (b = c);
a += b -= c;
a ??= b ||= c;
a = b = c = 1;
[a, b] = c = [];
({ a, b } = c = {} as any);
class C {
  field = (a = 1);
  static other: number = a = 2;
  #private = a = 3;
  ['computed'] = a = 4;
  declare declared: number;
}
for (let i = (a = 0); i < 1; i++) {}
for (a = b = 0; a < 1; ) {}
a.b = a.c = 1;
export default (a = b = c);
const arrow = () => (a = b = c);
// Not reported: something is between the two assignments.
accessorHolder: {
  class D {
    accessor field = (a = 1);
  }
}
const cast = (a = b) as any;
a = (b = c)!;
a = <any>(b = c);
a = (b = c) satisfies unknown;
a = (0, (b = c));
a = { b: (b = c) };
a = [(b = c)];
a = () => (b = c);
a[(b = c)] = 1;
function defaults(p = (a = b)) {}
const { x = (a = b) } = c;
enum E {
  A = 1,
}
a = b;
export { one, two, three, four, C, arrow, cast, defaults, x, E };
