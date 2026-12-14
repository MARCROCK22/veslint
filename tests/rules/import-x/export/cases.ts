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
