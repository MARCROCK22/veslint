declare const anyValue: any;
declare const unknownValue: unknown;
declare const maybeError: Error | undefined;
declare const errors: Error[];
declare const strings: string[];
class CustomError extends Error {}
class DeepError extends CustomError {}
interface ErrorShape extends Error {
  code: number;
}
declare const shaped: ErrorShape;
declare const readonlyError: Readonly<Error>;
declare const nestedReadonly: Readonly<Readonly<CustomError>>;
declare const readonlyString: Readonly<string>;
type MyReadonly<T> = { readonly [K in keyof T]: T[K] };
declare const ownReadonly: MyReadonly<Error>;
declare const intersection: Error & { extra: number };
declare const errorUnion: CustomError | TypeError;

// Promise.reject
Promise.reject(new Error('x'));
Promise.reject(new CustomError());
Promise.reject(new DeepError());
Promise.reject(shaped);
Promise.reject(readonlyError);
Promise.reject(nestedReadonly);
Promise.reject(readonlyString);
Promise.reject(ownReadonly);
Promise.reject(intersection);
Promise.reject(errorUnion);
Promise.reject(maybeError);
Promise.reject('text');
Promise.reject(5);
Promise.reject();
Promise.reject(undefined);
Promise.reject(anyValue);
Promise.reject(unknownValue);
Promise.reject(...errors);
Promise.reject(...strings);
Promise.reject((new Error('x')));
Promise.reject(('text'));
Promise.reject<string>('typed');
Promise['reject']('computed');
Promise[`reject`]('template');
const name = 'reject';
Promise[name]('constant');
let mutable = 'reject';
Promise[mutable as 'reject']('not static');
Promise?.reject('optional');
(Promise?.reject)('parenthesized chain');
(Promise.reject)('parenthesized');
Promise.reject!('non-null callee');
Promise.resolve('fine');
void Promise.reject`tagged`;

// Promise-like receivers
class MyPromise<T> extends Promise<T> {}
MyPromise.reject('subclass');
MyPromise.reject(new Error('x'));
declare const promiseInstance: Promise<number> & { reject(reason: unknown): void };
promiseInstance.reject('instance');
declare const thenable: { reject(reason: unknown): void };
thenable.reject('not a promise');
declare const ctor: PromiseConstructor;
ctor.reject('constructor value');
declare const eitherCtor: PromiseConstructor | typeof MyPromise;
eitherCtor.reject('union of constructors');
function generic<P extends PromiseConstructor>(p: P) {
  return p.reject('constrained');
}
void generic;

// new Promise
new Promise((resolve, reject) => {
  resolve(1);
  reject('text');
  reject(new Error('x'));
  reject();
  reject?.('optional call');
  (reject)('parenthesized');
  reject.call(null, 'member');
  void reject`tagged`;
  const inner = () => reject(maybeError);
  inner();
  setTimeout(reject, 1);
});
new Promise(function (resolve, reject) {
  resolve(1);
  reject(5);
});
new Promise(function* (resolve: unknown, reject: (reason: unknown) => void) {
  reject('generator');
  yield resolve;
});
new Promise((_, no) => no('renamed'));
new Promise((resolve, reject = () => {}) => {
  resolve(1);
  reject('default value');
});
new Promise((resolve, ...rest) => {
  resolve(1);
  rest[0]('rest');
});
new Promise((resolve, { length }) => {
  resolve(length);
});
new Promise(((resolve, reject) => {
  resolve(1);
  reject('parenthesized executor');
}));
new MyPromise((resolve, reject) => {
  resolve(1);
  reject('subclass constructor');
});
new ctor((resolve, reject) => {
  resolve(1);
  reject('constructor value');
});
declare const executor: (resolve: (value: number) => void, reject: (reason: unknown) => void) => void;
new Promise(executor);
new Promise((resolve, reject) => {
  resolve(1);
  new Promise((resolve2, reject2) => {
    resolve2(1);
    reject('outer from inner');
    reject2('inner');
  });
});
new Promise<number>((resolve, reject?: (reason: unknown) => void) => {
  resolve(1);
  reject?.('optional parameter');
});

// What can be an error for ESLint's own rule.
declare const value: any, x: any;
declare function call(): any;
namespace More {
  Promise.reject(value as Error); Promise.reject(<Error>value); Promise.reject(value!); Promise.reject(value satisfies unknown); Promise.reject('a' as any);
  Promise.reject(call()); Promise.reject(new Date()); Promise.reject(value.a); Promise.reject(value?.a); Promise.reject(call?.()); Promise.reject(value`a`); Promise.reject(await call());
  Promise.reject(value = 'a'); Promise.reject(value = call()); Promise.reject(value += 'a'); Promise.reject(value += value); Promise.reject(value &&= 'a'); Promise.reject(value ||= 'a'); Promise.reject(value ??= value); Promise.reject(value &&= value);
  Promise.reject((1, value)); Promise.reject((value, 1)); Promise.reject(value || 1); Promise.reject(1 || value); Promise.reject(value && 1); Promise.reject(1 && value); Promise.reject(value ?? 1); Promise.reject('a' || 'b');
  Promise.reject(value ? 1 : value); Promise.reject(value ? 1 : 2); Promise.reject({}); Promise.reject([]); Promise.reject(() => {}); Promise.reject(function () {}); Promise.reject(class {}); Promise.reject(/a/); Promise.reject(1n); Promise.reject(null); Promise.reject(true);
  Promise.reject(`a`); Promise.reject(`${value}`); Promise.reject(-value); Promise.reject(!value); Promise.reject(value + value); Promise.reject(value++); Promise.reject(typeof value); Promise.reject(void 0); Promise.reject(this); Promise.reject(import.meta); Promise.reject(import('a')); Promise.reject(call<string>);
  Promise.reject(undefined!); Promise.reject(undefined as any); Promise.reject((undefined)); Promise.reject(NaN); Promise.reject(...[]); Promise.reject(value, 1); Promise.reject(1, value);
  Promise['rej' + 'ect'](1); Promise[`rej${'ect'}`](1); Promise['reject']!(1); (Promise as any).reject(1); Promise!.reject(1); globalThis.Promise.reject(1); window.Promise.reject(1); Promise.reject.call(Promise, 1); new Promise.reject(1); Promise?.['reject']?.(1); (Promise.reject)(1); Promise.reject?.();
  function yields() { return function* () { Promise.reject(yield); }; }
}
function shadowedPromise(Promise: any) { Promise.reject(1); new Promise((resolve, reject) => { reject(1); }); }
function shadowedUndefined(undefined: any) { Promise.reject(undefined); }
new Promise((resolve, reject) => { reject(1); { const reject = (a: any) => a; reject(2); } function reject2(reject: any) { reject(3); } reject(reject(4)); reject.call(1); new reject(1); reject!(5); (reject as any)(6); reject<string>(7); [reject](8); });
new Promise(function reject(resolve, other) { reject(1); other(2); });
new Promise(function other(resolve, other) { other(1); });
new Promise(async (resolve, reject) => { reject(await 1); reject(value); });
new Promise((resolve, reject: any) => reject(1)); new Promise((resolve, reject = value) => reject(1)); new Promise((resolve, [reject]) => reject(1)); new Promise((resolve, ...reject) => reject(1));
new Promise((reject) => reject(1)); new Promise((reject, reject2) => reject(1)); new Promise((resolve, resolve2) => { resolve2 = 1; resolve2(); resolve2(undefined); });
new Promise(((resolve, reject) => reject(1)) as any); new Promise(((resolve, reject) => reject(1))!); new (Promise)((resolve, reject) => reject(1)); new (Promise as any)((resolve, reject) => reject(1)); new Promise<string>((resolve, reject) => reject(1)); Promise((resolve, reject) => reject(1));
new Promise(function (this: any, resolve, reject) { resolve(1); reject(2); }); new Promise(function (this: any, reject) { reject(1); });
new Promise((resolve, reject) => { var reject; reject(1); type reject = 1; });
class Promise2 extends Promise<any> { static m() { super.reject(1); this.reject(1); Promise.reject(1); } }
export default Promise.reject(1);
Promise.\u0072eject(1); P\u0072omise.reject(1);
