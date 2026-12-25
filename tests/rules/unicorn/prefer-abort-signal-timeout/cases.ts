declare const delay: number;
declare const settings: {delay: number};
declare const url: string;
const large = 2 ** 31;

// Reported
export function simple() {
	const controller = new AbortController();
	setTimeout(() => controller.abort(), 1000);
	return fetch(url, {signal: controller.signal});
}
export function named() {
	const abortController: AbortController = new AbortController();
	setTimeout(() => { abortController.abort(); }, delay);
	return [abortController.signal, abortController.signal.aborted];
}
export function other() {
	const timer = new AbortController();
	setTimeout(function () { timer.abort(); }, settings.delay)
	fetch(url, {signal: timer.signal!});
}
export function conflict(signal: unknown) {
	const controller = new AbortController();
	setTimeout(() => controller.abort(), 0);
	fetch(url, {signal: controller.signal});
}
export function innerConflict() {
	const controller = new AbortController();
	setTimeout(() => controller.abort(), 0);
	return (signal: unknown) => fetch(url, {signal: controller.signal});
}
export function shorthand(kind: number) {
	switch (kind) {
		case 1:
			const controller = new AbortController();
			setTimeout(() => controller.abort(), (1, 5) as number);
			fetch(url, {signal: controller.signal as AbortSignal});
	}
}
export function comments() {
	const controller = new AbortController(); // comment
	setTimeout(() => controller.abort(), 1000);
	return controller.signal;
}
export function commentsInside() {
	const controller = new AbortController(/* comment */);
	setTimeout(() => controller.abort(), 1000);
	return controller.signal;
}
export function commentsAfter() {
	const controller = new AbortController();
	setTimeout(() => controller.abort(), 1000); // comment
	return controller.signal;
}
export function sameLine() {
	const controller = new AbortController(); setTimeout(() => controller.abort(), 1000); return controller.signal;
}
{
	const controller = new AbortController();
	setTimeout(() => controller.abort(), 1000);
	(controller.signal);
}
namespace Space {
	const controller = new AbortController();
	setTimeout(() => controller.abort(), 1e3);
	fetch(url, {signal: controller.signal});
}
class Static {
	static {
		const controller = new AbortController();
		setTimeout(() => controller.abort(), 1e3);
		fetch(url, {signal: controller.signal});
	}
}

// Not reported
export function notReported() {
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), -1); controller.signal; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), 1.5); controller.signal; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), large); controller.signal; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), Infinity); controller.signal; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), '5' as any); controller.signal; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), (1, 5)); controller.signal; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), 5); }
	{ const controller = new AbortController(); setTimeout(() => controller.abort('reason'), 5); controller.signal; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), 5); controller.signal.reason; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), 5); controller.signal['throwIfAborted'](); }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), 5); const {signal} = controller; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), 5); const signal = controller.signal; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), 5); controller.abort(); controller.signal; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), 5); controller?.signal; }
	{ const controller = new AbortController(); setTimeout(() => controller.abort(), 5, 6); controller.signal; }
	{ const controller = new AbortController(); setTimeout(async () => controller.abort(), 5); controller.signal; }
	{ const controller = new AbortController(); const id = setTimeout(() => controller.abort(), 5); controller.signal; }
	{ let controller = new AbortController(); setTimeout(() => controller.abort(), 5); controller.signal; }
	{ const controller = new AbortController(), x = 1; setTimeout(() => controller.abort(), 5); controller.signal; }
	{ const controller = new AbortController() as AbortController; setTimeout(() => controller.abort(), 5); controller.signal; }
	{ const controller = new AbortController(); window.setTimeout(() => controller.abort(), 5); controller.signal; }
	{ const setTimeout: any = 0; const controller = new AbortController(); setTimeout(() => controller.abort(), 5); controller.signal; }
	{ const AbortSignal: any = 0; const controller = new AbortController(); setTimeout(() => controller.abort(), 5); controller.signal; }
	{ class AbortController { signal = 1; abort() {} } const controller = new AbortController(); setTimeout(() => controller.abort(), 5); controller.signal; }
}
export const controller = new AbortController();
setTimeout(() => controller.abort(), 1000);
controller.signal;
export {Space, Static};
