declare let foo: any, bar: any, key: string, descriptor: PropertyDescriptor;
declare function call(): any;

Object.defineProperty(foo, 'a', {value: 1});
Object.defineProperty(foo, 'not-valid', {value: 2, writable: true});
Object.defineProperty(foo, "__proto__", {value: 3});
Object.defineProperty(foo, 'default', {get() { return foo.a; }});

call();
Object.defineProperty(foo.bar, 'a', {value: 1});
Object.defineProperty(foo['bar'], 'b', {value: 2});

if (foo) {
	Object.defineProperty(foo, 0, {
		value: 1,

		writable: true,
	});
	Object.defineProperty(foo, '7', {
		get: () => {
			return 1;
		},
	});
	Object.defineProperty(foo, 1.5, {value: 1});
	Object.defineProperty(foo, `tpl`, {value: 1});
	Object.defineProperty(foo, 'x' + 'y', {value: 1});
	Object.defineProperty(foo, Symbol.iterator, {value: 1});
	Object.defineProperty(foo, Symbol.for('a'), {value: 1})
}

// Keys whose order would change, or that are the same.
{
	Object.defineProperty(foo, 'a', {value: 1});
	Object.defineProperty(foo, 0, {value: 1});
	call();
	Object.defineProperty(foo, 2, {value: 1});
	Object.defineProperty(foo, 1, {value: 1});
	call();
	Object.defineProperty(foo, Symbol.iterator, {value: 1});
	Object.defineProperty(foo, 'a', {value: 1});
	call();
	Object.defineProperty(foo, 4294967295, {value: 1});
	Object.defineProperty(foo, 1, {value: 1});
	call();
	Object.defineProperty(foo, 4294967294, {value: 1});
	Object.defineProperty(foo, '01', {value: 1});
	call();
	Object.defineProperty(foo, 1, {value: 1});
	Object.defineProperty(foo, '1', {value: 1});
	call();
	Object.defineProperty(foo, key, {value: 1});
	Object.defineProperty(foo, 'b', {value: 1});
	call();
	Object.defineProperty(foo, null as any, {value: 1});
	Object.defineProperty(foo, true as any, {value: 1});
}

// Descriptors that are not moved.
{
	Object.defineProperty(foo, 'a', {value: 1});
	Object.defineProperty(foo, 'b', descriptor);
	call();
	Object.defineProperty(foo, 'a', {value: call()});
	Object.defineProperty(foo, 'b', {value: 1});
	call();
	Object.defineProperty(foo, 'a', {value: 1});
	Object.defineProperty(foo, 'b', {value: foo});
	call();
	Object.defineProperty(foo, 'a', {value: foo});
	Object.defineProperty(foo, 'b', {value: bar});
	call();
	Object.defineProperty(foo, 'a', {value: undeclared});
	Object.defineProperty(foo, 'b', {value: undefined});
	call();
	Object.defineProperty(foo, 'a', {value: 1, get: undefined} as any);
	Object.defineProperty(foo, 'b', {value: undefined});
	call();
	Object.defineProperty(foo, 'a', {get: bar});
	Object.defineProperty(foo, 'b', {get: undefined, set(value) {}});
	call();
	Object.defineProperty(foo, 'a', {value: `a
		b`});
	Object.defineProperty(foo, 'b', {value: 1});
	call();
	Object.defineProperty(foo, 'a', {value: 1}); // comment
	Object.defineProperty(foo, 'b', {value: 1}); // comment
	call();
	Object.defineProperty(foo, 'a', {value: 1}); // comment
}

// Descriptors that are.
function getValue() { return 1; }
const known = {get: getValue, set: undefined};
const arrow = (value: unknown) => {};
Object.defineProperty(foo as any, 'a', ({value: 1}));
Object.defineProperty(foo!, ('b'), known);
Object.defineProperty(foo, ((0, 'c')), (0, {set: arrow, 'enumerable': !0}) as any);
Object.defineProperty(foo, "d", {value: {nested: [1, 2][0], other: function () { call(); }}} satisfies PropertyDescriptor);

// Targets.
class Target {
	static {
		Object.defineProperty(this.prototype, 'a', {value: 1});
		Object.defineProperty(this.prototype, 'b', {value: 2});
	}

	method() {
		Object.defineProperty(this, 'a', {value: 1});
		Object.defineProperty(this, 'b', {value: 2});
	}

	static other() {
		Object.defineProperty(this.prototype, 'a', {value: 1});
		Object.defineProperty(this.prototype, 'b', {value: 2});
	}
}
switch (foo) {
	case 1:
		Object.defineProperty(foo, 'a', {value: 1});
		Object.defineProperty(foo, 'b', {value: 1});
}

// Other calls.
Object.defineProperty(foo, 'a', {value: 1}); Object.defineProperty(bar, 'b', {value: 1});
Object.defineProperty?.(foo, 'a', {value: 1});
Object.defineProperty(foo, 'a', {value: 1});
Object['defineProperty'](foo, 'a', {value: 1});
Object.defineProperty(call(), 'a', {value: 1});
Object.defineProperty(call(), 'b', {value: 1});
(Object as any).defineProperty(foo, 'a', {value: 1});
