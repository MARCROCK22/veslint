declare const element: HTMLElement;
declare const handler: () => void;
declare const capture: boolean;

// Reported
element.addEventListener('click', handler, true);
element.addEventListener('click', handler, false);
element.addEventListener('click', handler, (true));
element.addEventListener('click', handler, /* before */ false /* after */);
element!.addEventListener('click', handler, true, );
(element as HTMLElement).addEventListener<'click'>('click', () => {
	element.addEventListener('é𝒳', handler, true);
}, false);

// Not reported
element.addEventListener('click', handler);
element.addEventListener('click', handler, capture);
element.addEventListener('click', handler, {capture: true});
element.addEventListener('click', handler, true as boolean);
element.addEventListener('click', handler, !0);
element.removeEventListener('click', handler, true);
element?.addEventListener('click', handler, true);
element.addEventListener?.('click', handler, true);
element['addEventListener']('click', handler, true);
addEventListener('click', handler, true);
// @ts-expect-error
element.addEventListener('click', handler, true, true);
element.addEventListener(...['click', handler] as const, true);
