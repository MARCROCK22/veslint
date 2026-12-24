// import-x/export: names exported twice, and `export *` without names.
export const x = 1;
export { x };
export { x as y };
export const { z, y, w: [v, ...u] } = { z: 1, y: 2, w: [1, 2] };
export function z() {}
export default 1;
export { x as default };
export * from './lib/only-default.mjs';
export * from './lib/broken.mjs';
export * from './lib/absent.mjs';
export * as x2 from './lib/esm.mjs';

export function overload(a: string): void;
export function overload(a: number): void;
export function overload(a: unknown) {}
export declare function declared(a: string): void;
export declare function declared(a: number): void;

export type T = string;
export const T = 1;
export interface T {}
export interface I {}
export interface I {}
export class I {}
export enum E { A }
export enum E { B }
export class K {}
export namespace K { export const k = 1; }
export function F() {}
export namespace F { export type A = 1; }
export namespace N { export const a = 1; export const a = 2; }
export namespace N { export const b = 1; export function b() {} }
export namespace OnlyTypes { export type A = 1; export interface B {} }
export const OnlyTypes = 1;
type Alias = string;
export type { Alias, Alias as T };
export { type Alias as Again, x as Again };
declare module 'other' {
	export const a: number;
	export const a: string;
	export default a;
}
declare global {
	export const g: number;
	export const g: string;
}
// A namespace alias is a value (4.20.4), also with `export type` or the name as a string.
export * as x from './lib/esm.mjs';
export * as alone from './lib/esm.mjs';
export * as twice from './lib/esm.mjs';
export type * as twice from './lib/more.mjs';
export * as 'a name' from './lib/esm.mjs';
export { x as 'a name' };
export * as default from './lib/esm.mjs';
export * as Typed from './lib/esm.mjs';
export interface Typed {}
export type Typed2 = string;
export type * as Typed2 from './lib/esm.mjs';
export * as Space from './lib/esm.mjs';
export namespace Space { export type A = 1; }
export namespace Space.Inner { export type A = 1; }
