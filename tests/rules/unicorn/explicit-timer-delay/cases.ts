/* global setTimeout, setInterval, window, globalThis, self, global */
declare const callback: () => void, args: any[], delay: number;
setTimeout(callback);
setInterval((callback));
setTimeout(callback,);
setTimeout(callback /* a */);
setTimeout(((callback)), /* b */);
setTimeout(callback as () => void);
setTimeout<[]>(callback);
window.setTimeout(callback);
(window).setTimeout(callback);
(window as any).setTimeout(callback);
window!.setTimeout(callback);
window?.setTimeout(callback);
window.setTimeout?.(callback);
window['setTimeout'](callback);
globalThis.setInterval(callback);
self.setInterval(callback);
global.setTimeout(callback);
setTimeout?.(callback);
setTimeout();
setTimeout(...args);
setTimeout(callback, ...args);
setTimeout(callback, delay);
setTimeout(callback, 0);
new (setTimeout as any)(callback);
const id = setTimeout(() => setTimeout(callback));
setTimeout(
  () => {
    callback();
  }, // c
);
function f(setTimeout: any, window: any) {
  setTimeout(callback);
  window.setTimeout(callback);
}
