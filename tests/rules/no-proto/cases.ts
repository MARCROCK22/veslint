declare const o: any;

// Reported.
const a = o.__proto__;
o['__proto__'] = null;

// Not reported.
const b = Object.getPrototypeOf(o);
const c = { __proto__: null };

// Patterns (10.17.0).
const { __proto__ } = o;
const { __proto__: d, '__proto__': e, [`__proto__`]: f, ['__proto__']: g } = o;
const { __proto__: h = 1, q: { __proto__: i } } = o;
let j: any;
({ __proto__: j } = o);
({ __proto__: j = 1, ...j } = { __proto__: null });
[{ __proto__: j }] = o;
for (const { __proto__: k } of o) {}
function parameter({ __proto__: l }: any, { __proto__ = 1 } = o) {}

// Not reported.
const __proto__key = '__proto__';
const { [__proto__key]: m, p: __proto__2, ...__proto__3 } = o;
