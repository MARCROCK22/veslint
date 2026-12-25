declare const url: string;
declare const firstSignal: AbortSignal;
declare const secondSignal: AbortSignal;
declare const maybe: AbortSignal | undefined;
declare const extended: AbortSignal & {extra: number};
declare const any: any;
declare const notSignal: EventTarget;
declare const signals: AbortSignal[];
declare const readonlySignals: readonly AbortSignal[];
declare const genericReadonly: ReadonlyArray<AbortSignal>;
declare const iterable: Set<AbortSignal>;
type Signal = AbortSignal;
type Signals = readonly Signal[];
type Tuple = [first: AbortSignal, second: Signal];
type Loop = Loop2;
type Loop2 = Loop;
interface MySignal extends AbortSignal {}
declare const mine: MySignal;
declare const aliased: Signals;
declare const tuple: Tuple;

// Reported
export function direct() {
	const controller = new AbortController();
	firstSignal.addEventListener('abort', () => controller.abort());
	secondSignal.addEventListener('abort', () => { controller.abort(); }, {once: true});
	return fetch(url, {signal: controller.signal});
}
export function named() {
	const abortController: AbortController = new AbortController();
	firstSignal.addEventListener('abort', () => abortController.abort(firstSignal.reason));
	extended.addEventListener('abort', function () { abortController.abort(extended.reason); }, true);
	mine.addEventListener(`abort`, () => abortController.abort(), {'passive': true, capture: false});
	return [abortController.signal, abortController.signal.aborted];
}
export function calls() {
	const controller = new AbortController();
	AbortSignal.timeout(1000).addEventListener('abort', () => controller.abort());
	(firstSignal as AbortSignal).addEventListener('abort', () => controller.abort());
	AbortSignal.any([firstSignal, secondSignal]).addEventListener('abort', () => controller.abort());
	return controller.signal;
}
export function onlyTwo() {
	const other = new AbortController();
	firstSignal.addEventListener('abort', () => other.abort());
	secondSignal.addEventListener('abort', () => other.abort())
	any.addEventListener('abort', () => other.abort());
	return other.signal;
}
export function loop() {
	const controller = new AbortController();
	for (const signal of signals) {
		signal.addEventListener('abort', () => controller.abort(signal.reason));
	}
	return controller.signal;
}
export function loops() {
	{ const controller = new AbortController(); for (const signal of readonlySignals) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of genericReadonly) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of aliased) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of tuple) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of [firstSignal, secondSignal]) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of [firstSignal, secondSignal] as const) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of ([firstSignal, secondSignal] as readonly AbortSignal[])) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of Array.of(firstSignal, secondSignal)) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of Array.from([firstSignal, secondSignal])) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of new Array(firstSignal, secondSignal)) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of Array(firstSignal, secondSignal)) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of signals!) signal!.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of readonlySignals as AbortSignal[]) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of (signals satisfies readonly AbortSignal[])) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
}
export function constants() {
	const pair = [firstSignal, secondSignal];
	const frozen = [firstSignal, secondSignal] as const;
	const typed: readonly AbortSignal[] = pair;
	{ const controller = new AbortController(); for (const signal of frozen) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of typed) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
}
export function parameters(options: {signal: AbortSignal}, given: AbortSignal[], ...rest: AbortSignal[]) {
	{ const controller = new AbortController(); for (const signal of given) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of rest) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
}
export function conflicts(signal: AbortSignal) {
	const controller = new AbortController();
	signal.addEventListener('abort', () => controller.abort());
	secondSignal.addEventListener('abort', () => controller.abort());
	return controller.signal;
}
export function generic<T extends AbortSignal, U extends readonly AbortSignal[]>(first: T, list: U, optional: T | undefined) {
	{ const controller = new AbortController(); first.addEventListener('abort', () => controller.abort()); secondSignal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of list) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); optional!.addEventListener('abort', () => controller.abort()); maybe!.addEventListener('abort', () => controller.abort()); controller.signal; }
}
export function comments() {
	const controller = new AbortController(); // comment
	firstSignal.addEventListener('abort', () => controller.abort());
	secondSignal.addEventListener('abort', () => controller.abort());
	return controller.signal;
}
export function commentsAfter() {
	const controller = new AbortController();
	firstSignal.addEventListener('abort', () => controller.abort());
	secondSignal.addEventListener('abort', () => controller.abort()); // comment
	return controller.signal;
}
switch (url) {
	case 'a':
		const controller = new AbortController();
		firstSignal.addEventListener('abort', () => controller.abort());
		secondSignal.addEventListener('abort', () => controller.abort());
		fetch(url, {signal: controller.signal as AbortSignal});
}

// Not reported
export function notReported(first: string) {
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); notSignal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); any.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); AbortSignal.abort().addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); controller.signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); secondSignal.addEventListener('abort', () => controller.abort(firstSignal.reason)); controller.signal; }
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); secondSignal.addEventListener('load', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); secondSignal.addEventListener('abort', () => controller.abort(), {signal: firstSignal}); controller.signal; }
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); secondSignal.addEventListener('abort', () => controller.abort(), {['once']: true}); controller.signal; }
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); secondSignal.addEventListener('abort', () => controller.abort()); }
	{ const controller = new AbortController(); firstSignal.addEventListener('abort', () => controller.abort()); secondSignal.addEventListener('abort', () => controller.abort()); controller.signal.reason; }
	{ const controller = new AbortController(); for (const signal of iterable) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of any) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of any as Loop) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of [firstSignal]) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of [firstSignal, controller.signal]) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of [firstSignal, ...signals]) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (let signal of signals) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const {signal} of [{signal: firstSignal}, {signal: secondSignal}]) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of signals.slice()) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const controller = new AbortController(); for (const signal of signals) firstSignal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const list = [firstSignal]; list.push(secondSignal); const controller = new AbortController(); for (const signal of list) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
	{ const list = [firstSignal, AbortSignal.abort()]; const controller = new AbortController(); for (const signal of list) signal.addEventListener('abort', () => controller.abort()); controller.signal; }
}
export async function awaited(list: AsyncIterable<AbortSignal>) {
	const controller = new AbortController();
	for await (const signal of list) signal.addEventListener('abort', () => controller.abort());
	return controller.signal;
}
