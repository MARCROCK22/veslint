import { type Thing, Value } from './source';
import type { Only } from './types';
import { data } from './data' with { type: 'one' };
export type { Thing };
export type { Value };
export type { Only };
export { more } from './data' with { type: 'two' };
export { data };
