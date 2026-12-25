/* Comments and Unicode: ñ 😀 */
export type A = [first: string, number];
export type B = [string, /* ñ */ second: number, boolean, ...rest: string[]];
export type C = [first: string, ...string[]];
export type D = [first: string, second?: number, ...rest: string[]];
export type E = [string, number?, ...string[]];
export type F = [string];
export type G = [first: string];
export type H = [];
export type I = [名前: string, '😀', [inner: string, number]];
export type J = readonly [a: string, (string)?];
export type K = [...a: string[], ...B];
export function f(...args: [a: string, number]): [string, b: number] { return ['a', 1]; }
export const g = [] as unknown as [a: string, [string, b: number]];
export interface L { m: [a: 1, 2]; }
