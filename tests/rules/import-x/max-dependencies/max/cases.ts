import { a } from './a';
import type { b } from './b';
export async function load() { return [a, await import('./c')]; }
