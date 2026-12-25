import a from 'a' with {};
import b from 'b' with { type: 'json' };
import c from 'c' with {/* c */};
export * from 'd' with {};
export { e } from 'e' with {};
export type { F } from 'f' with {};
const g = await import('g', {});
const h = await import('h', { with: {} });
const i = await import('i', { with: {}, other: 1 });
const j = await import('j', { with: { type: 'json' } });
const k = await import('k');
export { a, b, c, g, h, i, j, k };

// 81.0.2: the last `with` of the options counts, and what may define another one is kept.
declare const options81: ImportCallOptions, key81: string;
export const attributes81 = [
	import('a', { ['with']: {} }),
	import('b', { [`with`]: {} }),
	import('c', { ['with']: { type: 'json' } }),
	import('d', { with: { type: 'json' }, ['with']: {} }),
	import('e', { ...options81, with: {} }),
	import('f', { [key81]: {}, with: {} }),
];
