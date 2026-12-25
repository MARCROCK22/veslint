/* global window */
// Reported: only the direct calls.
eval('1');
(eval)('1');
eval<string>('1');
function own(eval: (code: string) => unknown) {
  return eval('1');
}
// Not reported.
eval?.('1');
(0, eval)('1');
(eval as any)('1');
eval!('1');
const alias = eval;
window.eval('1');
globalThis.eval('1');
this.eval('1');
export { own, alias };
