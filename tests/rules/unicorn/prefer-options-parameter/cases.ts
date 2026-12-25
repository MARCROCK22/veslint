/* Comments and Unicode: ñ 😀 */
interface Options { a?: string }
type Alias = { b: number };
class Instance { c = 1; }
interface Callable { (): void; d: number }
interface Constructable { new (): void; d: number }
interface List2 extends Array<string> { extra: string }
interface Map2 extends Map<string, string> { extra: string }
const constant = { a: 1 }, frozen = { a: 1 } as const;
let mutable = { a: 1 };
export function a(x?: string, options?: Options) {}
export function b(x: string, y?: string, options?: { a: string }) {}
export function c(x: string, options?: Options) {}
export function d(x = 1, /* ñ */ y?: number, options: Alias = { b: 1 }) {}
export function e(x?: string, { a }: Options = {}) {}
export function f(x?: string, y?: string) {}
export function g(x?: string, y?: Date) {}
export function h(x?: string, y?: Instance) {}
export function i(x?: string, y?: Callable) {}
export function j(x?: string, y?: Constructable) {}
export function k(x?: string, y?: string[]) {}
export function l(x?: string, y?: [string]) {}
export function m(x?: string, y?: Map<string, string>) {}
export function n(x?: string, y?: List2) {}
export function o(x?: string, y?: Map2) {}
export function p(x?: string, y?: Options | Alias) {}
export function q(x?: string, y?: Options | string) {}
export function r(x?: string, y?: Options & Alias) {}
export function s(x?: string, y?: {}) {}
export function t(x?: string, y?: Record<string, string>) {}
export function u(x?: string, y: any = constant) {}
export function v(x?: string, y: any = frozen as any) {}
export function w(x?: string, y: any = mutable) {}
export function x(x?: string, y: any = { ...constant }) {}
export function y(x?: string, y: any = Object.freeze({ a: 1 })) {}
export function z(x?: string, ...y: Options[]) {}
export function aa(x?: string, y?: Partial<Options>) {}
export function bb<T extends Options>(x?: string, y?: T) {}
export function cc(x?: string, y?: { [key: string]: string } | undefined) {}
export function dd(x?: string, y?: { (): void }) {}
export function ee(x?: string, y?: Readonly<Alias> | null) {}
export function ff({ a } = { a: 1 }, options?: Options) {}
export function gg(x?: string, y?: object) {}
export function hh(x?: string, y?: Promise<string>) {}
export function ii(x?: string, y?: Iterable<string>) {}
export function jj(x?: string, y?: Error) {}
export function oo(x = false, y?: Iterator<string>) {}
export function pp(x = false, y?: Set<string>) {}
export function qq(x = false, y?: Map<string, string>) {}
export function rr(x = false, y?: Promise<string>) {}
export function ss(x = false, y?: ReadonlySet<string> | ReadonlyMap<string, string>) {}
export function kk(x?: string, y?: Pick<Alias, 'b'>) {}
export type Fn = (x?: string, options?: Options) => void;
export type Ctor = new (x?: string, options?: Options) => object;
export interface Members { (x?: string, options?: Options): void; new (x?: string, options?: Options): object; method(x?: string, options?: Options): void; get value(): string; }
export abstract class Abstract { constructor(private x?: string, options?: Options) {} abstract method(x?: string, options?: Options): void; set value(value: string) {} }
export declare function declared(x?: string, options?: Options): void;
export const arrow = (名前?: string, 設定?: Options) => 1, fn = function (x?: string, options?: Options) {};
export const contextual: Fn = (x, options) => {}, contextual2: Fn = (x = 'a', options) => {};
export function overload(x?: string, options?: Options): void;
export function overload(x?: string, options?: Options) {}
export enum Kind { a } export function ll(x?: string, y?: Kind) {} export function mm(x?: string, y?: typeof constant) {} export function nn(x?: string, y?: typeof Instance) {}
export { mutable };
