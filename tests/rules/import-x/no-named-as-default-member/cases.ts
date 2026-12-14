// import-x/no-named-as-default-member: a named export read from the default one.
import main from './lib/esm.mjs';
import second, { foo } from './lib/esm.mjs';
import { default as third } from './lib/esm.mjs';
import names from './lib/no-names.mjs';
import broken from './lib/broken.mjs';
import absent from './lib/absent.mjs';
import * as ns from './lib/esm.mjs';

console.log(main.foo, main.baz, main['foo'], main?.bar, main!.bar, main.foo.deep);
console.log(second.foo, third.foo, names.foo, broken.foo, absent.foo, ns.foo, foo);
const { foo: a, bar, baz } = main;
const { ['foo']: b, ...rest } = main;
let c;
({ foo: c } = main);
const { foo: d } = third;
main.foo = 1;
function shadowed(main: any) {
	const { foo } = main;
	return main.bar + foo;
}
type T = typeof main.foo;
console.log(a, bar, baz, b, rest, c, d, shadowed);
export type { T };
