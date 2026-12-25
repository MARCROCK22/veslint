declare const a: any, b: any;
switch (a) {
}
switch (a) {
  // no default
}
switch (a) {
  case 1:
    b();
}
switch (a) {
  case 1:
    b();
  default:
}
switch (a) {
  default:
  case 1:
}
switch (a) {
  case 1:
    b();
  // no default
}
switch (a) {
  case 1: {
    // no default
  }
}
switch (a) {
  case 1: // no default
}
switch (a) {
  case 1: b(); /* No Default */ }
switch (a) {
  case 1:
    b();
  // no default
  // but another one
}
switch (a) {
  case 1:
    b();
  /**
   * no default
   */
}
switch (a) {
  case 1:
    b();
  // skip default, on purpose
}
switch (((a as string)), (b!)) {
  case (1):
    b();
}
switch /* ( */ (a /* ) */) /* ) */ { // )
  case (a): case 'x' as any: break;
}
switch (a) {
  case 1: switch (b) { case 2: } // no default
}
function inside(x: 'a' | 'b'): number {
  switch (x) { case 'a': return 1; case 'b': return 2; }
}
class Local {
  static { switch (a) { case 1: } }
  field = () => { switch (a) { case 1: } };
}
namespace Space { switch (a) { case 1: } }
label: switch (a) { case 1: break label; }
export {};
