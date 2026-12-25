// unicorn/prefer-promise-with-resolvers

declare const anything: any;
declare function use(value: unknown): void;

{
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
}
{
	let resolve;
	let reject;
	const promise = new Promise((resolve_, reject_) => {
		resolve = resolve_;
		reject = reject_;
	});
}
{
	let resolve, reject;
	const promise = new Promise((resolve_, reject_) => {
		reject = reject_;
		resolve = resolve_;
	});
}
{
	let reject;
	let resolve;
	const promise = new Promise(function (resolve_, reject_) {
		resolve = resolve_;
		reject = reject_;
	});
}
{
	let resolveJob;
	const job = new Promise<number>(resolve => {
		resolveJob = resolve;
	});
}
{
	let rejectJob;
	const job = new Promise<Map<string, number>>((_, reject) => {
		rejectJob = reject;
	});
}
{
	// typed: no fix
	let resolve: (value: number) => void;
	const promise = new Promise<number>(resolve_ => {
		resolve = resolve_;
	});
}
{
	let resolve: any = 1;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
}
{
	let resolve;
	const promise: Promise<unknown> = new Promise(resolve_ => {
		resolve = resolve_;
	});
}
{
	let resolve;
	const promise = new Promise((resolve_: any) => {
		resolve = resolve_;
	});
}
{
	let resolve;
	const promise = new Promise((resolve_): void => {
		resolve = resolve_;
	});
}
{
	let resolve;
	let promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
}
{
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	}), other = 1;
}
{
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	}).then(use);
}
{
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	}) as any;
}
{
	let resolve;
	use(1);
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
}
{
	let resolve, other;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
}
{
	let other;
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
}
{
	var resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
}
{
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
	resolve = anything;
}
{
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
	use(resolve);
}
{
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
	eval('resolve = 1');
}
{
	let resolve;
	// why
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
}
{
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_; // why
	});
}
{
	// why
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
	// why
}
{
	let resolve; let reject; const promise = new Promise((a, b) => { resolve = a; reject = b; })
	use(1);
}
{
	let both;
	const promise = new Promise((a, b) => { both = a; both = b; });
}
{
	let resolve;
	const promise = new Promise(resolve => { resolve = resolve; });
	const promise2 = new Promise(a => { resolve = a; resolve = a; });
	const promise3 = new Promise((a, b) => { a = b; });
	const promise4 = new Promise(a => { resolve ||= a; });
	const promise5 = new Promise(a => { resolve = a; use(1); });
	const promise6 = new Promise(a => { resolve = anything; });
	const promise7 = new Promise(a => { anything.resolve = a; });
	const promise8 = new Promise(a => { globalThing = a; });
	const promise9 = new Promise(a => {});
	const promise10 = new Promise(a => resolve = a);
	const promise11 = new Promise(async a => { resolve = a; });
	const promise12 = new Promise(function* (a) { resolve = a; });
	const promise13 = new Promise(() => { resolve = anything; });
	const promise14 = new Promise((a, b, c) => { resolve = a; });
	const promise15 = new Promise(({ a }) => { resolve = a; });
	const promise16 = new Promise((a, a) => { resolve = a; });
	const promise17 = new Promise(a => { resolve = a; }, 1);
	const promise18 = new Promise(a => { (resolve) = (a); });
	const promise19 = new Promise(a => { resolve = a as any; });
	const promise20 = new Promise(a => { [resolve] = a; });
	const promise21 = new globalThis.Promise(a => { resolve = a; });
	new Promise(a => { resolve = a; });
	use(new Promise(a => { resolve = a; }));
}
{
	const Promise = anything;
	let resolve;
	const promise = new Promise(resolve_ => {
		resolve = resolve_;
	});
}
switch (anything) {
	case 1:
		let resolve;
		const promise = new Promise(a => { resolve = a; });
}
function wrapper() {
	let resolve;
	const promise = new Promise(a => { resolve = a; });
	return { promise, resolve };
}
class Deferred {
	static {
		let reject;
		const promise = new Promise((_, b) => { reject = b; });
	}
	resolve: any;
	promise = new Promise(a => { this.resolve = a; });
}
namespace Space {
	let resolve;
	export const promise = new Promise(a => { resolve = a; });
	let resolve2;
	const promise2 = new Promise(a => { resolve2 = a; });
}
let resolveTop;
const top = new Promise(a => { resolveTop = a; });
let resolveExported;
export const exported = new Promise(a => { resolveExported = a; });
