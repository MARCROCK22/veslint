// unicorn/no-barrel-files

import a, { b } from './a';
import * as c from './c';
import type { D } from './d';
export { a, b, c };
export type { D };
export * from './e';
export * as f from './f';
export { g } from './g';
export {};
export default a;
// end
