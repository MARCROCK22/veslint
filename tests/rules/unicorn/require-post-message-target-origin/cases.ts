declare const message: unknown, options: any, args: any[], anything: any, port: MessagePort;
declare const frame: HTMLIFrameElement, worker: Worker, maybe: Window | null, mixed: Window | MessagePort;
declare const custom: { postMessage(message: unknown, targetOrigin?: string): void };
declare const wide: { postMessage(message: unknown, targetOrigin: string | object): void };
window.postMessage(message);
window.postMessage(message,);
window.postMessage((message));
window.postMessage(message /* a */);
window.postMessage(message, /* b */);
window.postMessage(
  message,
);
window.postMessage(message, '*');
window.postMessage(message, options);
window.postMessage(message, {});
window.postMessage(message, { });
window.postMessage(message, {/* c */});
window.postMessage(message, { transfer: [] });
window.postMessage(message, {
  transfer: [],
});
window.postMessage(message, {
	// d
	transfer: [],
});
window.postMessage(message, ({ transfer: [] }));
window.postMessage(message, { transfer: [] } as any);
window.postMessage(message, <any>{});
window.postMessage(message, { targetOrigin: '/' });
window.postMessage(message, { 'targetOrigin': '/' });
window.postMessage(message, { ['target' + 'Origin']: '/' });
window.postMessage(message, { [options]: '/' });
window.postMessage(message, { ...options });
window.postMessage(message, { transfer() {} });
window.postMessage?.(message);
window?.postMessage(message);
window['postMessage'](message);
window.postMessage();
window.postMessage(...args);
window.postMessage(message, ...args);
window.parent.postMessage(message);
window.top!.postMessage(message);
window.opener.postMessage(message);
(window as any).postMessage(message);
(window.opener as any)?.postMessage(message);
frame.contentWindow!.postMessage(message);
frame.contentWindow?.postMessage(message, { transfer: [] });
anything.contentWindow.postMessage(message);
anything['contentWindow'].postMessage(message);
anything.postMessage(message);
document.defaultView!.postMessage(message);
document.defaultView?.postMessage(message);
maybe?.postMessage(message);
mixed.postMessage(message);
mixed.postMessage(message, {});
port.postMessage(message);
worker.postMessage(message, {});
custom.postMessage(message);
custom.postMessage(message, {});
wide.postMessage(message);
self.postMessage(message);
globalThis.postMessage(message);
postMessage(message);
function f<T extends Window>(a: T, window: any, b: typeof globalThis) {
  a.postMessage(message);
  window.postMessage(message);
  window.parent.postMessage(message);
  b.postMessage(message);
}
