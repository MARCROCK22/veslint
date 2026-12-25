// The properties that pass a binding through are more than the ones that make a value.
import { a, b, c, d } from './a';
const own = 1;
export default {
	a,
	b: b.c,
	c: c?.d,
	d: d as string,
	e: a!,
	f: <string>b,
	g: c satisfies string,
	h: d<string>,
	i: (a),
	...b,
	j: 'text',
	k() {},
	get l() { return 1; },
	m: own + 1,
	['n']: a,
};
