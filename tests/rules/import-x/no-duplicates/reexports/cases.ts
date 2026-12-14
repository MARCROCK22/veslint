// `export … from` and the text after `?`.
import { a } from './a?x';
import { b } from './a?y';
import { c } from './a?x';
import { c2 } from './a';
export { d } from './d';
export { e } from './d';
export { f, } from './f';
export { g as g, f } from './f';
export type { H } from './h';
export type { I } from './h';
export { j } from './h';
export * from './d';
export * as k from './d';
export {} from './d';
export { l } from './l'; // a comment
export { m } from './l';
export { a, b, c, c2 };
