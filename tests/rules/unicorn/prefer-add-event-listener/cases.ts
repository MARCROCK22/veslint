declare const element: HTMLElement & Record<string, any>;
declare const elements: HTMLElement[];
declare const handler: () => void;
declare const accepted: boolean;
declare let worker: Worker;

// Fixed
element.onclick = handler;
element.onclick2 = handler;
(element as HTMLElement).ondblclick = handler;
element!.onauxclick = handler;
(<HTMLElement>element).onkeydown = (event) => { event.key; };
elements[0].onkeyup = function (this: any, event) { return; };
element.onkeypress = (handler);
element.onfocus = ((() => {}));
element.onblur = handler as () => void;
element.onmouseup = handler!;
element.oncopy = async () => false;
element.oncut = function* () { return false; } as any;
element.onanimationstart = handler.bind(element);
element.onwebkitTransitionEnd = handler;
if (accepted) { element.onpaste = handler } else element.onreset = handler;
do element.onsubmit = handler; while (false);
new (class { #private = 1; x() { this.y.onselect = handler; } y = element })();
(accepted ? element : elements[1]).oninput = handler;
new Image().onload = handler;
(new Image).onload = handler;
(await Promise.resolve(element)).onwheel = handler;
'é𝒳'.length; element.onscroll = () => { 'é𝒳'; };

// Not fixed
element.ondrag = () => false;
element.ondragend = function (event) { if (event.cancelable) { return false; } };
const cancel = () => false; element.ondragenter = cancel;
element.ondragleave = event => !event.ctrlKey;
element.ondragover = null;
element.ondragstart = undefined;
element.ondrop = void 0 as any;
element.onpointerdown = null as never;
element.onpointerup = null!;
element.onpointermove = undefined satisfies undefined;
element.onpointerout ||= handler;
element.onpointerover ??= handler;
element.onpointerenter = element.onpointerleave = handler;
const alias = (element.onplay = handler);
element.onpause = 'text' as any;
element.onplaying = handler();
element.onprogress = [] as any;
element.onseeked = [] ;
element./* comment */onseeking = handler;
element.onstalled = /* comment */ handler;
element.onsuspend = (handler /* comment */);
worker.onmessage = handler;
worker.onerror = handler;
window.onbeforeunload = handler;
window.onbeforeunload = () => 'text';
window.onbeforeunload = () => { return 'text'; };
element.ontoggle = handler;
function nested() { (element as any).ontoggle = null; }
class Private {
	#onclick: any;
	onclick: any;
	constructor() { this.#onclick = handler; this.onclick = handler; }
	set() { this.#onclick = null; }
}

// Fixed
self.onbeforeunload = () => {};
globalThis.onbeforeunload = function () { return; };
/* before */ elements[/* keep */ 2].ontimeupdate = handler; // after
element.onvolumechange = () => { /* keep */ };

// Not reported
element['onclick'] = handler;
element[`onclick`] = handler;
element.unknown = handler;
element.onunknown = handler;
element.on = handler;
element.onclick.x = handler;
element.onclick;
delete element.onclick;
[element.onclick] = [handler];
(element.onclick as any) = handler;
export {alias, nested, Private};
