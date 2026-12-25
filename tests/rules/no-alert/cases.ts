declare const dec: any, a: any;
alert('x');
confirm('x');
prompt('x');
alert?.('x');
window.alert('x');
window['alert']('x');
window[`confirm`]('x');
window?.prompt?.('x');
(window?.alert)('x');
(alert)('x');
((window)).alert('x');
globalThis.alert('x');
globalThis['prompt']('x');
this.alert('x');
self.alert('x');
top!.alert('x');
window!.alert('x');
(window as any).alert('x');
(alert as any)('x');
alert!('x');
alert<string>('x');
window.alert<string>('x');
new alert('x');
alert`x`;
window[a]('x');
window.window.alert('x');
window.Alert('x');
\u0061lert('x');
window.\u0061lert('x');
window['al\x65rt']('x');
alert(confirm('x'));
alert('x').toString();
function parameter(alert: any, window: any, x = alert()) {
  alert('x');
  window.alert('x');
  globalThis.alert('x');
}
function byDefault(x = alert('x'), { y = window.alert('x') } = {} as any) {}
function hoisted() {
  alert('x');
  function alert(x: any) {}
}
function inner() {
  { const alert = a; alert('x'); }
  alert('x');
  const globalThis = a;
  globalThis.alert('x');
  { globalThis.confirm('x'); }
}
class Fields {
  x = alert('x');
  static y = window.alert('x');
  z = this.alert('x');
  alert(x: string) {}
  #alert() { this.#alert(); }
  @alert('x') decorated() {}
  @alert('x') field = 1;
  [alert('x')] = 1;
  method(@alert('x') p: any) {}
  static { alert('x'); this.alert('x'); }
}
@alert('x') class Decorated {}
class Extended extends (alert('x') as any) {}
enum Values { A = alert('x') as any }
namespace Space { alert('x'); window.alert('x'); }
namespace Declares { const alert = a; alert('x'); }
type T = typeof alert;
type U = typeof window.alert;
export {};
