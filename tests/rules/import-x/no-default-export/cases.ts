// import-x/no-default-export: named exports only.
const a = 1, b = 2;
export default a;
export { b as default, a as c };
export { 'x-y' as default, default as d } from './e';
export * as default from './f';
export * as g from './g';
export type { H as default } from './h';
export { default } from './i';
export { a as 'default' };
