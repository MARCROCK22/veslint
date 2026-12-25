// unicorn/prefer-global-this

declare const anything: any;

window;
self;
global;
globalThis;
window.foo;
window.document.body;
window?.foo;
window?.foo?.();
window.foo();
new window.Foo();
window!.foo;
(window as any).foo;
(window as any)!.close();
(<any>window).foo;
self.foo;
self.close();
self['foo'];
global.foo;
global.close();
global[anything];
window[anything];
window['foo'];
(window as any)['foo'];
window.window;
window.self.foo;
foo.window;
const { a } = window;
const { b } = self;
const c = { window, self: self, global: window };
const d = [window, ...self as any];
const e = { [window as any]: 1 };
use(window, self);
function use(...values: any[]) { return window; }
function shadowed(window: any, self: any) { return [window, self]; }
{ const global = 1; use(global); }
{ let globalThis: any; window.foo; use({ window }); }
{ type globalThis = 1; window.foo; }

typeof window;
typeof window !== 'undefined';
typeof (window as any);
typeof window!;
typeof window.foo;
typeof self === 'undefined';
typeof global;
type Window1 = typeof window;
type Window2 = typeof window.foo;
type Window3 = typeof self.foo.bar;
type Window4 = Window;
type Window5 = window;

'foo' in window;
'close' in window;
`close` in window;
'close' in (window as any);
'close' in self;
'addEventListener' in window;
'onload' in window;
'ontouchstart' in window;
anything in window;
window in anything;
'close' + window;

window = 1;
window.foo = 1;
window.name = 'a';
window.onload = () => {};
window.onclick = () => {};
window ||= 1;
window++;
self = 1;
({ window } = anything);
({ window = 1 } = anything);
({ a: window } = anything);
({ a: window = self } = anything);
[window, self] = anything;
[window = self] = anything;
for (window of anything);
for (window.foo of anything);
for (const x of window as any);

window.name;
window.locationbar;
window.close();
window.closed;
window.top;
window.parent;
window.opener;
window.frames;
window.length;
window.open();
window.postMessage(1);
window.navigation;
window.event;
window.screen;
window.innerWidth;
window.scrollTo(0, 0);
window.devicePixelRatio;
window.onscroll;
window.onmessage;
window.onscrollend;
window.onpageswap;
window.onfoo;
window.on;
window.location;
window.navigator;
window.requestAnimationFrame(use);
window.setTimeout(use);
window.constructor;
window.toString();
window?.close();
window.close.call(window);

window.addEventListener('load', use);
window.addEventListener(`load`, use);
window.addEventListener('click', use);
window.addEventListener(anything, use);
window.addEventListener(...anything);
window.addEventListener();
window.addEventListener;
window.addEventListener?.('click', use);
window?.addEventListener('click', use);
window.addEventListener!('click', use);
window.removeEventListener('resize', use);
window.removeEventListener('keydown', use);
window.dispatchEvent(new Event('load'));
window.dispatchEvent('load' as any);
window.dispatchEvent('load');
new window.addEventListener('click');
self.addEventListener('load', use);
global.addEventListener('load', use);
anything(window.addEventListener);

/* a */ window /* b */.foo;
void window.foo;
export { window };
export { self as self2 };
export default window;
class Derived extends window.Foo { window = window; self = 1; }
enum Kind { A = window.foo }
label: window.foo;
const jsdoc = /** @type {typeof window} */ (window);
