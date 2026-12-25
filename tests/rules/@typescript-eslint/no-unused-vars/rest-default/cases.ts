// The default value of a rest parameter is an error, and is not in the tree.
const inDefault = 1;
export function rest(...items = inDefault) {}
export const arrow = (...[first = 2, second] = [inDefault]) => second;
export class A { method(first = 1, ...others = [inDefault]) {} }
