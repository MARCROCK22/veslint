import type {MouseEvent as ReactMouseEvent, ReactNode} from 'react';
declare const element: HTMLElement;
declare const wait: () => Promise<void>;
declare const use: (...values: unknown[]) => void;
declare const items: AsyncIterable<number> & Iterable<number>;
declare const resource: AsyncDisposable & Disposable;
type NotEvent = {currentTarget: string};

// Reported
element.addEventListener('click', async event => {
	use(event.currentTarget);
	await wait();
	use(event.currentTarget, event!.currentTarget, (event as Event).currentTarget, event?.currentTarget);
	use((event satisfies Event).currentTarget!.addEventListener);
});
element.addEventListener('click', event => {
	setTimeout(() => { use(event.currentTarget); });
	queueMicrotask(function () { use(event.currentTarget); });
	class Inner { field = event.currentTarget; static { use(event.currentTarget); } method() { return event.currentTarget; } }
	use(Inner);
});
async function handler(clickEvent: MouseEvent) {
	for await (const item of items) {
		use(item, clickEvent.currentTarget);
	}
	use(clickEvent.currentTarget);
}
function* generator(e: Event) {
	use(e.currentTarget);
	yield;
	use(e.currentTarget);
}
async function loop(evt: Event) {
	for (let index = 0; index < 2; index++) {
		use(evt.currentTarget);
		await wait();
	}
}
async function loopHeader(evt: Event) {
	for (const target of [evt.currentTarget]) {
		await wait();
		use(target);
	}
}
async function whileLoop(evt: Event) {
	while (evt.currentTarget) {
		await wait();
	}
}
async function doLoop(evt: Event) {
	do {
		use(evt.currentTarget);
		const nested = async () => { await wait(); };
		use(nested);
	} while (use(evt.currentTarget));
}
async function using1(evt: Event) {
	{
		await using disposable = resource;
		use(evt.currentTarget, disposable);
	}
	use(evt.currentTarget);
}
async function using2(evt: Event) {
	for (await using disposable of [resource]) {
		use(evt.currentTarget, disposable);
	}
}
async function using3(evt: Event) {
	for (await using disposable = resource; ;) {
		use(evt.currentTarget, disposable);
		break;
	}
	use(evt.currentTarget);
}
class Handlers {
	async method({event}: {event: Event}) { await wait(); return event.currentTarget; }
	async other(event: ReactMouseEvent) { await wait(); return event.currentTarget; }
	async unknown(event) { await wait(); return event.currentTarget; }
	async union(event: Event | undefined) { await wait(); return event?.currentTarget; }
	async rest(...event: Event[]) { await wait(); return (event as any).currentTarget; }
	async default(event = new Event('x')) { await wait(); return event.currentTarget; }
	async sameLine(event: Event) { return [await wait(), event.currentTarget]; }
	async order(event: Event) { return [event.currentTarget, await wait()]; }
	constructor(private event: Event) { setTimeout(() => event.currentTarget); }
	set setter(event: Event) { setTimeout(() => event.currentTarget); }
}

// Not reported
async function known(event: number, e: NotEvent, evt: string[], clickEvent: ReactNode) {
	await wait();
	use((event as any).currentTarget, (event as any)['currentTarget']);
	use(e.currentTarget, (evt as any).currentTarget, (clickEvent as any).currentTarget);
}
async function names(evente: Event, ClickEvent: Event, Event: any, click_Event: Event, éEvent: Event) {
	await wait();
	use(evente.currentTarget, ClickEvent.currentTarget, Event.currentTarget, click_Event.currentTarget, éEvent.currentTarget);
}
async function others(event: Event) {
	await wait();
	use(event.target, event['currentTarget'], event[`currentTarget`]);
	const evt = event;
	use(evt.currentTarget);
}
type FunctionType = (event: Event) => typeof event.currentTarget;
try {} catch (event: any) { setTimeout(() => event.currentTarget); }
export {handler, generator, loop, loopHeader, whileLoop, doLoop, using1, using2, using3, Handlers, known, names, others};
export type {FunctionType};
