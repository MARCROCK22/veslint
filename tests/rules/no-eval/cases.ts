/* global window, global */
// Reported: direct calls, whatever the variable is.
eval('1');
eval?.('1');
(eval)('1');
eval<string>('1');
function own(eval: (code: string) => unknown) {
  return eval('1');
}
// Reported: the global `eval` where it is not called.
const alias = eval;
const typed: typeof eval = alias;
(0, eval)('1');
(eval as any)('1');
eval!('1');
(<any>eval)('1');
new (eval as any)('1');
eval.call(null, '1');
const holder = { eval, other: eval, eval: 1 };
export { eval as again };
const { a = eval } = { a: undefined } as any;
enum Kind {
  A = eval('1') as any,
}
type OfEval = ReturnType<typeof eval>;
// Reported: through the global object, at the name of the property.
window.eval('1');
window?.eval('1');
(window?.window).eval('1');
window['eval']('1');
window[`eval`]('1');
window.window.window.eval;
global.eval('1');
global.global['eval'];
globalThis.eval;
globalThis /* comment */ . /* comment */ eval('1');
(globalThis).globalThis.eval('1');
window.\u0065val('1');
// Not reported: TypeScript's wrappers hide the global object, or it is another one.
(window as any).eval('1');
window!.eval('1');
window.globalThis.eval('1');
window[eval]('1');
window.other('1');
typeof window.eval;
type OfWindow = typeof window.eval;
self.eval('1');
function shadowed(window: any, globalThis: any) {
  window.eval('1');
  globalThis.eval('1');
}
// Not reported: `this` is not the global object in a module.
this.eval('1');
function strict() {
  this.eval('1');
}
class C {
  eval() {}
  field = this.eval();
  static {
    this.eval();
  }
  method() {
    this.eval();
    return () => this['eval']();
  }
  accessor value = this.eval();
}
namespace Space {
  export const inner = eval;
}
abstract class D {
  abstract eval(code: string): void;
  run(callback = eval) {
    this.eval('1');
  }
}
/* eslint-disable-next-line no-eval */
eval('1');
export { own, typed, holder, a, Kind, OfEval, OfWindow, shadowed, strict, C, Space, D };
