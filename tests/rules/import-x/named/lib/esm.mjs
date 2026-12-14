export const value = 1;
export function fn() {}
export class Klass {}
export const { a, b: { c }, ...rest } = { a: 1, b: { c: 1 } };
export const [first, , ...others] = [1, 2, 3];
export { value as renamed };
export * as ns from './deep.mjs';
const local = 1;
