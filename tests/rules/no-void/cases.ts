declare const foo: any;
// Reported.
void 0;
void foo();
(void foo());
const a = void 0;
const b = void 0 as any;
const c = (void foo)!;
(void 0).x;
const d = () => void foo();
const e = [void 0, { x: void 0 }];
if (foo === void 0) {
}
async function f(x = void 0) {
  await void foo;
  void (await foo);
  return void void foo;
}
void foo(), foo();
foo ? void 0 : foo;
export default void 0;
// Not reported: a type.
function g(): void {}
type T = (this: void) => void;
typeof foo;
delete foo.x;
export { a, b, c, d, e, f, g, T };
