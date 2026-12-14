// The modules of a group are not the same.
import { a } from './x?a';
import { b } from './x?b';
import { c } from './x?a';
import { d } from 'other';
import { e } from 'other';
export { f } from 'other';
import { g } from './y';
export { h } from 'other';
export { a, b, c, d, e, g };
