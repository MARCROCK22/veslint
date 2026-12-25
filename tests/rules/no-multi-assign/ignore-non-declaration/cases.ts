let a: any, b: any, c: any;
// Reported: the ones of a declaration or of a class field.
const one = (a = b);
let two = a = b = c;
class C {
  field = a = b = c;
}
// Not reported.
a = b = c;
a += b = c;
for (a = b = 0; a < 1; ) {}
export { one, two, C };
