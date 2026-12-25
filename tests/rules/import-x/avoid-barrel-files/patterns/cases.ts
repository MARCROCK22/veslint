// Each name of a pattern is a declaration, exported or not.
const { a, b: { c, ...d }, e = 1 } = {} as any, [f, , [g], ...h] = [] as any, {} = {}, i = 1;
export { a, c, d, e, f, g, h, i };
export { j } from './j';
