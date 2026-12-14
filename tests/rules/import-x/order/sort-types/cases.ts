// The types as the other imports, with an empty line around the ones of several lines.
import type { A } from './a';
import type { B } from '../b';

import type {
  C,
} from 'fs';
import { c } from 'fs';
import { d } from '../d';

import { e } from '../e';
import {
  f,
} from './f';
import { g } from './g';
export { c, d, e, f, g };
export type { A, B, C };
