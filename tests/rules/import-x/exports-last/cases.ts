// import-x/exports-last: exports at the end of the file.
export const a = 1;
export { b } from './b';
export * from './c';
export default function d() {}
import { e } from './e';
export type F = typeof e;
export namespace G {
  export const inner = 1;
  const own = inner;
}
const last = a;
export { last };
export as namespace H;
