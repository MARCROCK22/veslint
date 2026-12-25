// Modifiers only TypeScript's checker reports: typescript-estree has the export of a declaration only
// when its first modifier is `export`, and what follows it is the declaration.
export export const a = 1;
export export default class extends Array {}
export export default function () {}
export export declare namespace B {}
export export { a };
export export * from 'c';
export export default a;
async export function d() {}
async export default function () {}
declare export const e: number;
declare export class F {}
declare export module 'g' {
	let h: string;
}
declare export * from 'i';
export import type j from 'k';
export import { l } from 'm';
abstract declare class O {}
export abstract declare class P {}
