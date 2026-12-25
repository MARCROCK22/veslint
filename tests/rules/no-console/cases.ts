declare const a: any, dec: any;
console.log('x');
console.error('x', console.warn);
console['log']('x');
console[a]('x');
console[`info`]('x');
console?.log('x');
console.log?.('x');
(console.log)('x');
(console).log('x');
((console)).log('x')
a();
console.log('hazard')
[1].map(String);
a()
console.log('hazard');
(a)();
a()
console.log('hazard');
`x`;
a()
console.log('hazard');
++a;
a();
console.log('none');
[1].map(String);
{ console.log('none'); [1].map(String); }
a()
console.log('hazard');
/a/.test(a);
if (a) console.log('x');
if (a) { console.log('x'); } else console.log('y');
for (;;) { console.log('x'); break; }
label: console.log('x');
switch (a) { case 1: console.log('x'); default: console.log('y') }
console.log('x'), a();
void console.log('x');
new console.log('x');
console.log`x`;
const f = () => console.log('x');
const g = () => { console.log('x') };
foo(console.log);
console.log;
console;
console.log.call(console, 'x');
console.log = a;
console!.log('x');
(console as any).log('x');
console.log!('x');
console.log<string>('x');
window.console.log('x');
globalThis.console.log('x');
const { log } = console;
class Local {
  x = console.log('x');
  static { console.log('x'); }
  @console.log('x') method(p = console.log('x')) { console.log('x'); }
  [console.log('x') as any] = 1;
  #console = 1;
  y() { this.#console; }
}
@(console.log('x')) class Decorated {}
enum Values { A = console.log('x') as any }
namespace Space { console.log('x'); { console.log('y'); } }
type T = typeof console.log;
type U = Console;
function shadowed(console: any) { console.log('x'); }
{ const console = a; console.log('x'); }
function foo(x: any) { /* before */ console.log('x'); /* after */ }
c\u006fnsole.log('x');
console.l\u006fg('x');
export {};
