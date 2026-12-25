declare const element: HTMLElement;
declare const wait: () => Promise<void>;
declare const name: 'passive';

// Reported
element.addEventListener('touchstart', event => { event.preventDefault(); }, {passive: true});
element.addEventListener('touchstart', event => event.preventDefault(), {capture: true, passive: true, once: true});
element.addEventListener('touchstart', function (event) { event.preventDefault(); }, {'passive': true});
element.addEventListener('touchstart', function (event: TouchEvent) { if (event.cancelable) event?.preventDefault(); }, {passive: (true)});
element.addEventListener('touchstart', (event => { event!['preventDefault'](); }) as EventListener, {passive: true as const} as const);
element.addEventListener('touchstart', (event => { (event as Event).preventDefault!(); }), {passive: false, passive: true} as any);
element['addEventListener']('touchstart', event => { event[`preventDefault`](); }, {passive: true});
element?.addEventListener('touchstart', event => { event.preventDefault?.(); }, {passive: true});
addEventListener('touchstart', async event => { event.preventDefault(); await wait(); }, {passive: true});
addEventListener!('touchstart', event => { event.preventDefault(); }, {passive: true});
element.addEventListener('é𝒳', event => { 'é𝒳'; event.preventDefault(); }, {passive: true, 'é𝒳': 1} as any);
element.addEventListener('touchstart', (event, ...rest: any[]) => { for (;;) { event.preventDefault(); } }, {passive: true, method() {}} as any);

// Not reported
element.addEventListener('touchstart', event => { event.preventDefault(); }, {passive: false});
element.addEventListener('touchstart', event => { event.preventDefault(); }, {passive: true, passive: false} as any);
element.addEventListener('touchstart', event => { event.preventDefault(); }, {[name]: true});
element.addEventListener('touchstart', event => { event.preventDefault(); }, {passive: true, ...{}});
element.addEventListener('touchstart', event => { event.preventDefault(); }, true);
element.addEventListener('touchstart', event => { event.preventDefault(); });
element.addEventListener('touchstart', async event => { await wait(); event.preventDefault(); }, {passive: true});
element.addEventListener('touchstart', async event => { for (;;) { event.preventDefault(); await wait(); } }, {passive: true});
element.addEventListener('touchstart', event => { setTimeout(() => { event.preventDefault(); }); }, {passive: true});
element.addEventListener('touchstart', function* (event) { event.preventDefault(); } as any, {passive: true});
element.addEventListener('touchstart', event => { event = new Event('x') as any; event.preventDefault(); }, {passive: true});
element.addEventListener('touchstart', (event = new Event('x') as any) => { event.preventDefault(); }, {passive: true});
element.addEventListener('touchstart', ({preventDefault}) => { preventDefault(); }, {passive: true});
element.addEventListener('touchstart', (event) => { const other = event; other.preventDefault(); }, {passive: true});
element.addEventListener('touchstart', (event) => { event.stopPropagation(); }, {passive: true});
element.removeEventListener('touchstart', event => { event.preventDefault(); }, {passive: true} as any);
