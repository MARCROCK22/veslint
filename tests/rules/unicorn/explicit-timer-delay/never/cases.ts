/* global setTimeout, setInterval, window, globalThis, self, global */
declare const callback: () => void, args: any[];
setTimeout(callback, 0);
setInterval((callback), (0));
setTimeout(callback, 0,);
setTimeout(callback, -0);
setTimeout(callback, +(-0));
setTimeout(callback, 0.0);
setTimeout(callback, 0x0);
setTimeout(callback, 0n as any);
setTimeout(callback, '0' as any);
setTimeout(callback, 0 as number);
setTimeout(callback, ~0);
setTimeout(callback, 0, 1);
setTimeout(callback);
setTimeout(callback, 1);
setTimeout(callback /* a */, 0);
setTimeout(callback, /* b */ 0);
setTimeout(callback, 0 /* c */);
setTimeout(callback, (/* d */ 0));
setTimeout(callback, 0, /* e */);
setTimeout(...args, 0);
window.setTimeout(callback, 0);
globalThis?.setInterval(callback, 0);
self.setTimeout?.(callback, 0);
setTimeout(
  callback,
  0,
);
