// import-x/avoid-barrel-files: a module that exports more than three names and declares fewer.
export { a, b } from './a';
export { c, type D } from './b';
export * from './c';
export * as e from './d';
export const { x, ...rest } = { x: 1, y: 2 }, {} = {}, [, [z] = [1]] = [1, [2]];
export import fs = require('fs');
export type { T } from './t';
export declare function declared(): void;
export abstract class Shape {}
export enum Color { Red }
export namespace Space {}
