export {};
declare const iterator: Iterator<number>, asyncIterator: AsyncIterator<number>, name: string, other: object;
type Later = Promise<void>;
type Thenable = {then(resolve: (value: number) => void): void};

class Dispose {
	async [Symbol.dispose]() {}
}
class DisposeStatic {
	static async [Symbol.dispose]() {}
	async [Symbol.asyncDispose]() {}
}
class DisposeBoth {
	async [Symbol['dispose']]() {}
	[Symbol['asyncDispose']]() {}
}
class DisposeAnnotated {
	[Symbol.dispose](): Promise<void> { return Promise.resolve(); }
}
class DisposeUnion {
	[Symbol.dispose](): void | PromiseLike<void> { return Promise.resolve(); }
}
class DisposeAlias {
	[Symbol.dispose](): Later { return Promise.resolve(); }
}
class DisposeInferred {
	[Symbol.dispose]() { return Promise.resolve(); }
}
class DisposeThenable {
	[Symbol.dispose](): Thenable { return null!; }
}
class DisposeMaybe {
	[Symbol.dispose](): Later | undefined { return undefined; }
}
class DisposeAny {
	[Symbol.dispose](): any { return Promise.resolve(); }
}
class DisposeGenerator {
	*[Symbol.dispose]() {}
	static async *[Symbol.dispose]() {}
}
class DisposeField {
	[Symbol.dispose] = async () => {};
	static [Symbol.dispose] = () => Promise.resolve();
	accessor [Symbol.dispose] = async () => {};
}
class DisposeAccessor {
	get [Symbol.dispose]() { return async () => {}; }
}
const disposeObject = {
	async [Symbol.dispose]() {},
	['key']: 1,
	[Symbol.iterator]: null,
	asyncDispose: 1,
};
const disposeSpread = {...other, async [Symbol.dispose]() {}};
const disposeUnknown = {[name]: 1, [Symbol[`dispose`]]: async function () {}};
const disposeWrapped = {[Symbol.dispose]: (async () => {}) as () => Later};

class Iterable {
	async *[Symbol.iterator]() { yield 1; }
}
class IterableTemplate {
	async *[Symbol[`iterator`]]() { yield 1; }
	static async *[Symbol.asyncIterator]() { yield 1; }
}
class IterableBoth {
	async *[Symbol.iterator]() { yield 1; }
	async *[Symbol.asyncIterator]() { yield 1; }
}
class IterableNotGenerator {
	async [Symbol.iterator]() { return iterator; }
	static [Symbol.iterator](): Promise<Iterator<number>> { return Promise.resolve(iterator); }
}
const iterables = [
	{[Symbol.iterator]: () => Promise.resolve(iterator)},
	{[Symbol.iterator]: function () { return Promise.resolve(iterator); }},
	{[Symbol.iterator]() { return Promise.resolve(iterator); }},
	{[Symbol.iterator]() { return iterator; }},
	{*[Symbol.iterator]() {}},
];

class AsyncIterable1 {
	async [Symbol.asyncIterator]() { return asyncIterator; }
	static [Symbol.asyncIterator]() { return Promise.resolve(asyncIterator); }
}
class AsyncIterable2 {
	async *[Symbol.asyncIterator]() {}
	static [Symbol.asyncIterator]() { return asyncIterator; }
}
class AsyncIterable3 {
	async [Symbol?.asyncIterator]() { return asyncIterator; }
	async ['asyncIterator']() { return asyncIterator; }
	async asyncIterator() { return asyncIterator; }
	async [Symbol.asyncDispose]() {}
}
abstract class Abstract {
	abstract [Symbol.dispose](): Promise<void>;
	[Symbol.iterator](): Promise<Iterator<number>>;
	[Symbol.iterator](): any { return iterator; }
}
