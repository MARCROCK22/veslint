import { a } from './broken';
import broken from './broken';
import * as all from './broken';
export * from './broken';

export const uses = [a, broken, all.b];
