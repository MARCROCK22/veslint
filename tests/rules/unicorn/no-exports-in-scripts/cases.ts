#!/usr/bin/env node
// unicorn/no-exports-in-scripts

const a = 1;
export { a };
export const b = 1;
export {};
export * from './a';
export * as c from './a';
export { d } from './a';
export type E = 1;
export interface F {}
export type { G } from './a';
export function h() {}
export class I {}
export default a;
export import j = Space.k;
export as namespace L;
namespace Space {
	export const k = 1;
	export { a };
}
declare module 'module' {
	export const m: number;
	export default m;
}
