// import-x/no-empty-named-blocks: no `{}` without names.
import {} from './a';
import{}from'./b';
import a, {} from './c';
import b,{}from './d';
import type {} from './e';
import {}/* comment */from './g';
import {
} from
  './h';
import './i' with {};
import {} from './j' with {};
import { d } from './k';
import type from './l';
import type, {} from './m';
export { a, b, d, type };
