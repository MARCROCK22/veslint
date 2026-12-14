import * as ns from './ns';
import { ns_a } from './other';
const a = 1;
export const value = [ns.a, ns_a, a, `${ns.b}`, { [ns.c]: ns.d }];
