declare const a: any;
declare function alert(x: string): void;
import { window } from './cases';
import type { prompt } from './cases';
const globalThis = a;
alert('x');
window.alert('x');
globalThis.alert('x');
confirm('x');
prompt('x');
@alert('x') class Decorated { @alert('x') method(@alert('x') p: any) {} }
class Local { @confirm('x') method(confirm: any) { confirm('x'); } }
function shadow() { return alert('x'); }
const f = (x = alert('x')) => window.alert('x');
class alerted { x = alert('x'); static { alert('x'); } [alert('x') as any] = 1; }
enum Values { A = alert('x') as any }
export { window, prompt };
