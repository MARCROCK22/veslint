declare const element: HTMLElement;
declare const handler: () => void;
declare const options: AddEventListenerOptions;
declare const key: string;
declare const method: 'type';

// Reported
element.addEventListener('touchstart', () => {});
element.addEventListener('touchmove', function () {});
element.addEventListener(`touchend`, ((() => {})));
element.addEventListener('wheel', event => { event.deltaY; });
element.addEventListener('mousewheel', event => { event!.type; (event as Event).type; event?.target?.addEventListener; });
element.addEventListener('wheel', function (this: HTMLElement) { this.click(); });
element.addEventListener('wheel', function (this: HTMLElement, event) { event.stopPropagation(); });
element.addEventListener('wheel', event => { event[key as 'type']; });
element.addEventListener('wheel', event => { event['type'].length; });
element.addEventListener('wheel', event => { const inner = function () { return arguments; }; inner(); });
element.addEventListener('wheel', function () { const inner = function () { return arguments; }; inner(); });
element.addEventListener('wheel', function () { class A { method() { return arguments; } } new A(); });
element.addEventListener('wheel', () => {}, false);
element.addEventListener('wheel', () => {}, true);
element.addEventListener('wheel', () => {}, undefined);
element.addEventListener('wheel', () => {}, null as any);
element.addEventListener('wheel', () => {}, null);
element.addEventListener('wheel', () => {}, {});
element.addEventListener('wheel', () => {}, { });
element.addEventListener('wheel', () => {}, {/* comment */});
element.addEventListener('wheel', () => {}, {capture: true});
element.addEventListener('wheel', () => {}, {capture: true, });
element.addEventListener('wheel', () => {}, {capture: true /* comment */});
element.addEventListener('wheel', () => {}, {/* comment */ capture: true});
element.addEventListener('wheel', () => {}, {
	capture: true,
	once: false,
});
element.addEventListener('wheel', () => {}, {
	capture: true, once: false
});
element.addEventListener('wheel', () => {}, {
	capture: true, // comment
});
element.addEventListener('wheel', () => {}, {passive: false});
element.addEventListener('wheel', () => {}, {'passive': (false), once: true});
element.addEventListener('wheel', () => {}, {passive: true, passive: false} as any);
element.addEventListener('wheel', () => {}, {passive: true, passive: false});
element!.addEventListener<'wheel'>('wheel', () => {}, );

// Not reported
element.addEventListener('click', () => {});
element.addEventListener('wheel', handler);
element.addEventListener('wheel', () => {}, {passive: true});
element.addEventListener('wheel', () => {}, {passive: key as any});
element.addEventListener('wheel', () => {}, options);
element.addEventListener('wheel', () => {}, {...options});
element.addEventListener('wheel', () => {}, {[key]: true});
element.addEventListener('wheel', event => { event.preventDefault(); });
element.addEventListener('wheel', event => { event['preventDefault'](); });
element.addEventListener('wheel', event => { event!.preventDefault(); });
element.addEventListener('wheel', event => { (event as any).nativeEvent.preventDefault(); });
element.addEventListener('wheel', event => { event[method](); });
element.addEventListener('wheel', event => { (event as any)[key].call(event); });
element.addEventListener('wheel', event => { handler.call(event); });
element.addEventListener('wheel', event => { let type: typeof event; });
element.addEventListener('wheel', event => { (event as any).type = 1; });
element.addEventListener('wheel', event => { delete (event as any).type; });
element.addEventListener('wheel', event => { for ((event as any).x of []) {} });
element.addEventListener('wheel', event => { (event as any).x.y++; });
element.addEventListener('wheel', ({deltaY}) => { deltaY; });
element.addEventListener('wheel', (...events) => { events; });
element.addEventListener('wheel', function () { return arguments; });
element.addEventListener('wheel', function () { return () => arguments; });
element.addEventListener('wheel', (() => {}) as EventListener);
element?.addEventListener('wheel', () => {});
element['addEventListener']('wheel', () => {});
addEventListener('wheel', () => {});
