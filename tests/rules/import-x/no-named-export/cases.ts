// import-x/no-named-export: only a default export.
export const a = 1;
export type B = string;
export { a as c };
export { a as default };
export { a as d, a as default };
export * from './e';
export * as f from './f';
export * as default from './g';
export {};
export default a;
export = a;
