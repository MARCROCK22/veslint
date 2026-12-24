import data from './data.json' with { type: 'json' };
import data2 from './data.json' with { 'type': 'json' };
export * from './data.json' with { type: 'json' };
export { default as d } from './data.json' with { 'type': 'json' };
export { data, data2 };
import data3 from './data.json' with { type: 'json', 'mode': 'x' };
export { data3 };
// 6.1: the options of an import type only take the `with` keyword as their key.
type Json1 = import('./data.json', { with: { type: 'json' } });
type Json2 = import('./data.json', { with: { 'type': 'json' } });
type Json3 = typeof import('./data.json', { with: { type: 'json', 'mode': 'x' } });
type Json4 = typeof import('./data.json', { with: { 'type': 'json' } });
type Json5 = import('./data.json', { with: { 'resolution-mode': 'import' } }).Name<string>;
export type { Json1, Json2, Json3, Json4, Json5 };
export const json = import('./data.json', { with: { type: 'json' } });
export const json2 = import('./data.json', { 'with': { 'type': 'json' } });
