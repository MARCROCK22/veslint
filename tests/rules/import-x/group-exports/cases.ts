// import-x/group-exports: one export declaration, and one per source.
declare const module: any, exports: any, foo: any;
export const a = 1;
export { b } from './b';
export { c } from './b';
export { d } from './d';
export type E = string;
export type { F } from './b';
export type { G } from './b';
export interface H {}
export {};
module.exports = { a };
module.exports.b = 1;
module['exports'].c = 1;
module.exports.d.e = 1;
exports.f = 1;
exports.g.h = 1;
foo().module.exports = 1;
module[`exports`] = 1;
export default a;
export * from './b';
export namespace N {
  export const inner = 1;
}
