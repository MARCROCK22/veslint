// import-x/no-named-default: `import a` and not `import { default as a }`.
import { default as a } from './a';
import { b, 'default' as c } from './b';
import { type default as D } from './d';
import type { default as E } from './e';
export { default as f } from './f';
export { a, b, c, D, E };
