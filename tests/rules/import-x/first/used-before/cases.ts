// An import used before it does not move, nor do the ones after it.
import { a } from './a';
const value = [a, b];
import { z } from './z';
import { b } from './b';
import { c } from './c';
export { value, z, c };
