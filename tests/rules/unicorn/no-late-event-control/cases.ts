import type {MouseEvent as ReactMouseEvent, ReactNode} from 'react';
import type * as React from 'react';
declare const element: HTMLElement;
declare const wait: () => Promise<void>;
declare const use: (...values: unknown[]) => void;
type NotEvent = {preventDefault(): void};
type Alias = MouseEvent;

// Reported
element.addEventListener('click', async event => {
	event.preventDefault();
	await wait();
	event.preventDefault();
	event.stopPropagation();
	event.stopImmediatePropagation();
	event['preventDefault']();
	event[`preventDefault`]();
	event['prevent' + 'Default']();
	event?.preventDefault();
	event.preventDefault?.();
	event!.preventDefault();
	(event as Event).preventDefault();
	(event satisfies Event).preventDefault();
});
element.addEventListener('click', event => {
	setTimeout(() => { event.preventDefault(); });
	class Inner { field = event.preventDefault(); method() { event.stopPropagation(); } }
	use(Inner);
});
function* generator(event: Event) {
	event.preventDefault();
	yield;
	event.preventDefault();
	setTimeout(() => event.preventDefault());
}
async function* asyncGenerator(event: Event) { event.preventDefault(); }
async function typed(x: Event, y: ReactMouseEvent, z: React.KeyboardEvent, w: Alias, v: Event | null, u: CustomEvent<string>) {
	await wait();
	x.preventDefault();
	y.preventDefault();
	z.preventDefault();
	w.preventDefault();
	v?.preventDefault();
	u.preventDefault();
}
async function argument(event: any) { event.preventDefault(await wait()); }
async function loop(event: Event) {
	for (;;) { event.preventDefault(); await wait(); }
}
async function destructured({event}: {event: Event}, [evt]: Event[]) {
	await wait();
	event.preventDefault();
	evt.preventDefault();
}
async function unannotated(event) { await wait(); event.preventDefault(); }

// Not reported
async function known(event: number, e: NotEvent, evt: string[], clickEvent: ReactNode, x, y: any) {
	await wait();
	(event as any).preventDefault();
	e.preventDefault();
	(evt as any).preventDefault();
	(clickEvent as any).preventDefault();
	x.preventDefault();
	y.preventDefault();
}
async function others(event: Event) {
	const local = event;
	await wait();
	local.preventDefault();
	event.composedPath();
	(event.preventDefault)!();
	use(event.preventDefault);
	const {preventDefault} = event;
	preventDefault();
	const nested = (event: Event) => event.preventDefault();
	use(nested);
}
async function sync(event: Event) { event.preventDefault(); await wait(); }
export {generator, asyncGenerator, typed, argument, loop, destructured, unannotated, known, others, sync};
