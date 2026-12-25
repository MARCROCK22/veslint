const x: any = {}, b = 'b';
const sorted = { a: 1, b: 2, c: 3 }, reversed = { c: 3, b: 2, a: 1 }, one = { b: 1 }, none = {};
const cases = { a: 1, B: 2, c: 3, D: 4 }, upper = { B: 1, a: 2, C: 3 }, same = { a: 1, a: 2, A: 3 };
const numbers = { 1: 1, 10: 1, 2: 1, 0x3: 1, 1e1: 1, 1n: 1, '01': 1, .5: 1, 1_000: 1 }, natural = { a1: 1, a10: 1, a2: 1, a02: 1, 'a 1': 1, 'a-1': 1, a1b: 1, a1a: 1 };
const texts = { 'b-c': 1, 'a b': 2, '': 3, 'é': 4, z: 5, 'e': 6, É: 7, 𐐀: 8, '\uffff': 9, '\u{1f600}': 10, _: 11, $: 12, Z: 13, '#': 14 };
const computed = { b: 1, [b]: 2, a: 3, ['a']: 4, [`z`]: 5, [`y${b}`]: 6, c: 7, [x.y]: 8, b: 9, [1 + 1]: 10, a1: 11, [null as any]: 12, [/a/ as any]: 13, a0: 14, [x]: 15, w: 16, ['x' as const]: 17, a2: 18 };
const spread = { c: 1, ...x, b: 2, a: 3, ...{ d: 1, c: 2 }, ...x };
const methods = { c() {}, get b() { return 1; }, set b(v) {}, async a() {}, *generator() {}, async *another() {}, 'quoted'() {}, [b]() {}, constructor() {} };
const shorthand = { x, b, a: { z: 1, y: { c: 1, b: 2 }, x: [{ q: 1, p: 2 }] }, B: () => ({ n: 1, m: 2 }) };
const lines = {
	e: 1,
	d: 2,

	c: 3,
	// a comment
	b: 4,

	// a comment after a blank line
	a: 5,
	// a comment before a blank line

	z: 6, /* the same line */ y: 7

	, x: 8,
	w: 9
	/* over

	lines */,
	v: 10,

	...x,
	u: 11,

	[x.y]: 12,
	t: 13,
	[`a${b}`]: 14,

	[x.z]: 15,
	s: 16,
	r: 17,
};
const { d, c: renamed, a = { g: 1, f: 2 }, ...rest } = { d: 1, c: 2, a: undefined, b: 3 } as any;
({ d: x.d, c: x.c, a: x.a } = { d: 1, c: 1, a: 1 });
function f({ b, a }: { b: number; a: number } = { b: 1, a: 2 }) { return { b, a } as const; }
class K { b = 1; a = { d: 1, c: 2 }; z() {} y() {} }
interface I { b: number; a: number; } type T = { b: 1; a: 2 }; enum E { B, A }
import json from './data.json' with { type: 'json', resolution: 'x', a: 'b' };
import('./data.json', { with: { type: 'json', a: 'b' } });
const typed = { b: 1, a: 2 } satisfies any, cast = <any>{ b: 1, a: 2 }, generic = x<string>({ b: 1, a: 2 }), prototype = { __proto__: null, a: 1, 'constructor': 1, B: 1 };
const long = { a: 1, b: 2, d: 3, c: 4 }, three = { b: 1, a: 2, c: 3 };
