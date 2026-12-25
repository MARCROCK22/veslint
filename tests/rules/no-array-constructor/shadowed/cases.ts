import { Array } from './array';
const a = new Array(1, 2);
function inner(Array: any) { return Array(1, 2); }
export { a, inner };
