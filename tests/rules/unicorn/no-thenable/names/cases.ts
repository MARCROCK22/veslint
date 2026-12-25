// unicorn/no-thenable (81.0.2): the name of an export may be a string; the one of a type is no value.
function resolve() {}
export { resolve as 'then' };
export { 'then' as other } from './handlers.js';
export type { Shape as 'then2' } from './types.js';
export { type Shape as then } from './types.js';
