export {};
declare const target: any, proto: any, name: string, getter: () => number, factory: () => any, cond: boolean;
declare function mutate(value: unknown): void;

// Fields that do not go together.
Object.defineProperty(target, 'a', {get() { return 1; }, value: 1} as any);
Reflect.defineProperty(target, 'a', {set(value) {}, writable: undefined} as any);
Object.defineProperties(target, {a: {get: getter, writable: false} as any, 'b': {value: 1}});
Object.create(proto, {[Symbol.iterator]: {get: undefined, value: 1} as any, [name]: {}});

// Not an object.
Object.defineProperty(target, 'a', null as any);
Object.defineProperty(target, 'a', `text ${name}` as any);
Object.defineProperty(target, 'a', (void 0)!);
Object.defineProperty(target, 'a', Symbol.for('x') as any);
Object.defineProperty(target, 'a', /re/ as any);
Object.defineProperty(target, 'a', (() => {}) as any);
Object.defineProperties(target, {a: 1, b: 'x', c: false, d: 10n, e: []} as any);

// Accessors that cannot be called.
Object.defineProperty(target, 'a', {get: 1, set: 'text'} as any);
Object.defineProperty(target, 'a', {get: {}, set: []} as any);
Object.defineProperty(target, 'a', {get: null, set: /re/} as any);
Object.defineProperty(target, 'a', {get: -1, set: typeof name} as any);
Object.defineProperty(target, 'a', {get: void 0, set: undefined});
Object.defineProperty(target, 'a', {get: factory(), set: cond ? getter : 1} as any);
Object.defineProperty(target, 'a', {get get() { return getter; }});
Object.defineProperty(target, 'a', {get: String, set: Object.keys} as any);
Object.defineProperty(target, 'a', {get: Math, set: Symbol.iterator} as any);

// Unknown fields.
Object.defineProperty(target, 'a', {writeable: true, value: 1} as any);
Object.defineProperty(target, 'a', {'writeable': true} as any);
Object.defineProperty(target, 'a', {["writeable"]: true} as any);
Object.defineProperty(target, 'a', {writeable: true, writable: true} as any);
Object.defineProperty(target, 'a', {writeable: true, get: getter} as any);
Object.defineProperty(target, 'a', {["write" + /* kept */ "able"]: true} as any);
Object.defineProperty(target, 'a', {Value: 1, ENUMERABLE: true, 0: 1, 1.50: 2, 3n: 3} as any);
Object.defineProperty(target, 'a', {[Symbol.iterator]: 1, [Symbol.for('key')]: 2, [null as any]: 3} as any);
{
	const writeable = true;
	Object.defineProperty(target, 'a', {writeable} as any);
}

// The prototype of the descriptor.
Object.defineProperty(target, 'a', {__proto__: null, get: 1} as any);
Object.defineProperty(target, 'a', {__proto__: proto, get: 1} as any);
Object.defineProperty(target, 'a', {['__proto__']: null, get: 1} as any);
Object.defineProperties(target, {__proto__: {get: {}}, own: {set: 1}} as any);

// Keys nothing is known of, and the last property of a key.
Object.defineProperty(target, 'a', {get: 1, ...proto} as any);
Object.defineProperty(target, 'a', {[name]: 1, get: 1} as any);
Object.defineProperty(target, 'a', {get: 1, value: 1, ['get']: getter, value2: 1} as any);
Object.defineProperties(target, {1: {get: 1}, ['1']: {value: 1}, 0: {get: 2}} as any);

// Descriptors in variables.
const shared = {get: 1} as any;
Object.defineProperty(target, 'a', shared);
Object.defineProperty(target, 'b', shared!);
const nested = {set: 'x'}, map = {nested, other: {value: 1, foo: 1}} as any;
Object.defineProperties(target, map);
Object.create(proto, map);
const mutated = {get: 1} as any;
mutate(mutated);
Object.defineProperty(target, 'a', mutated);
const read = {get: 1} as any;
mutate(read.get);
Object.defineProperty(target, 'a', read);
export const exported = {get: 1} as any;
Object.defineProperty(target, 'a', exported);
const typed = {get: 1} as any;
type Typed = typeof typed;
Object.defineProperty(target, 'a', typed);
Object.defineProperty(target, 'a', late);
const late: any = {get: 1};
const primitive: any = 1;
Object.defineProperty(target, 'a', primitive);

// Other calls.
const method = 'defineProperty';
Object[method](target, 'a', {get: 1} as any);
Object['define' + 'Properties' as 'defineProperties'](target, {a: {get: 1} as any});
Reflect['defineProperty'](target, 'a', {get: 1} as any);
Object?.defineProperty(target, 'a', {get: 1} as any);
Object.defineProperty?.(target, 'a', {get: 1} as any);
(Reflect as any).defineProperties(target, {a: {get: 1}});
(Reflect as any).create(target, {a: {get: 1}});
globalThis.Object.defineProperty(target, 'a', {get: 1} as any);
Object.defineProperty(...([target, 'a'] as const), {get: 1} as any);
