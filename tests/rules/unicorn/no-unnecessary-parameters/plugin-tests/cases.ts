/* The cases of the plugin's tests with a linter of their own, each in a block. */
export {};
declare const first: any, second: any, decorate: any;

// inferred predicates
{
	const value: unknown = "text" as unknown;
	function isString(value: unknown) {
		return typeof value === "string";
	}
	if (isString(value)) {
		value.toUpperCase();
	}
	if (isString(value)) {
		value.toUpperCase();
	}
}
{
	/** @overload @param {unknown} input @returns {input is string} */
	/** @param {unknown} value @returns {boolean} */
	function isString(value) {
		return typeof value === "string";
	}
	const value = /** @type {unknown} */ ("text");
	if (isString(value)) {
		value.toUpperCase();
	}
	if (isString(value)) {
		value.toUpperCase();
	}
}
{
	const value: unknown = "text" as unknown;
	function isString(value: unknown, extra = 1) {
		extra.toFixed();
		return typeof value === "string";
	}
	if (isString(value)) {
		value.toUpperCase();
	}
	if (isString(value, undefined)) {
		value.toUpperCase();
	}
}

// each typed parameter
{ function format(value: number, unit: string) { return [value, unit]; } [format(1, "px"), format(1, "px")]; }

// runtime, syntax and comments
{ function format(value: number /* keep */) { return value; } format(1); format(1); }
{ function format(value: number) { return value; } format(/* keep */ 1); format(1); }
{ function format(value: number) { value++; return value; } format(1); format(1); }
{ function format(value: number) { type Value = typeof value; return value; } format(1); format(1); }
{ function format(value = {}) { return value; } format(); format(); }
{ const saved = {}; function format(value = saved) { return value; } format(); format(); }

// annotations in comments
{ function format(value) { return value; } [format(1), format(1)]; }
{ /** @param {number} value */ function format(value) { return value.toFixed(); } [format(1), format(1)]; }
{ /** Format a value. @param {number} value */ function format(value) { return value.toFixed(); } [format(1), format(1)]; }
{ /** @type {(value: number) => string} */ const format = value => value.toFixed(); [format(1), format(1)]; }
{
	// @ts-check
	function format(value) { let result = value; result = "text"; return result; } [format(1), format(1)];
}
{
	/// @ts-check
	function format(value) { let result = value; result = "text"; return result; } [format(1), format(1)];
}
{ const format = /** @type {(value: number) => number} */ (value => value); [format(1), format(1)]; }
{ const format = /** @type {(value: number) => number} */ (function (value) { return value; }); [format(1), format(1)]; }
{
	/** @param {number} value */

	function format(value) { return value; } [format(1), format(1)];
}
{
	/** @param {number} value */
	// Format a value.
	function format(value) { return value; } [format(1), format(1)];
}
{ function format(value) { return value; } /** @param {string} text */ function describe(text) { return text; } describe("example"); [format(1), format(1)]; }
{ /** @type {new (value: number) => {value: number}} */ const Point = class { constructor(value) { this.value = value; } }; [new Point(1).value, new Point(1).value]; }
{ /** @constructor */ function Point(value) { this.value = value; } const first = new Point(1); const second = new Point(1); first.value = "text"; [first.value, second.value]; }
{ /** @typedef {{name: string}} Shape */ /** @implements {Shape} */ class User { constructor(name) { this.name = name; } } const user = new User(""); new User(""); user.name = 0; }
{ /** @extends {Array<string>} */ class Items extends Array { constructor(value) { super(); this.push(value); } } [new Items(1)[0], new Items(1)[0]]; }
{ /** @param {number} value */ const format = function (value) { return value; }; format(1); format(1); }
{ class Formatter { /** @param {number} value */ #format(value) { return value; } run() { this.#format(1); this.#format(1); } } }
{
	// Format a value.
	function format(value) { return value; } [format(1), format(1)];
}
{ function format(value) { /* @ts-check */ return value; } [format(1), format(1)]; }

// constructors
{ class Point { constructor(value) { this.value = value; } } [new Point(1).value, new Point(1).value]; }
{ function Point(value) { this.value = value; } [new Point(1).value, new Point(1).value]; }
{ const Point = class Inner { constructor(value) { this.value = value; } }; [new Point(1).value, new Point(1).value]; }
{ function create(value) { return {value}; } [create(1).value, new create(1).value]; }

// recursion
{
	const graph = {a: 'b', b: 'a'};

	function walk(node, seen = new Set()) {
		if (seen.has(node)) {
			return node;
		}

		seen.add(node);
		return walk(graph[node], seen);
	}

	walk('a');
	walk('b');
}
{
	function walk(node, seen = new Set()) {
		seen.add(node.value);
		return node.next ? walk(node.next, seen) : seen;
	}
	const sets = [
		walk({value: 1, next: {value: 2}}),
		walk({value: 3, next: {value: 4}}, undefined),
	];
	[sets.map(set => [...set]), sets[0] === sets[1]];
}

// several parameters
{ function format(first, second, third) { return [first, second, third]; } format(1, 2, 3); format(1, 2, 3); }
{
	function format(value, unit) {
		return value + unit;
	}
	class Point {
		constructor(x, y, z) {
			this.point = [x, y, z];
		}
	}
	function walk(value, unit) {
		return value.next ? walk(value.next, unit) : value.value + unit;
	}
	[
		format(1, 'px'),
		format(2, 'px'),
		new Point(1, 2, 0).point,
		new Point(3, 4, 0).point,
		walk({next: {value: 1}}, 'px'),
		walk({value: 2}, 'px'),
	];
}
{ function format({value, ...rest}) { return [value, rest]; } [format({value: 1, other: 2}), format({value: 1, other: 3})]; }
{ function format(first, second = first) { second++; return [first, second]; } [format(1), format(2)]; }
{ function format(callback) { const secret = 1; return callback("typeof secret"); } format(eval); format(eval); }
{ function format(first, second = first) { var first = 10; return second; } [format(1), format(2)]; }

// parameters declared again in the body
{ function format(value = 1) { var value; return value; } [format(), format()]; }
{ function format({value}) { var value; return value; } [format({value: 1}), format({value: 1})]; }
{ function format(first, second = first) { var second; return second; } [format(1), format(2)]; }
{ function format(first, second = first) { function second() { return 10; } return second(); } [format(1), format(2)]; }

// snapshots
{ let count = 0; function * format(value = ++count) { yield value; } const first = format(); const second = format(); [count, first.next().value, second.next().value]; }
{ function format(value /* signature */) { return value; } format(/* argument */ 1); format(1); }
{ function format(value = {}) { return value; } const values = [format(), format()]; values[0] === values[1]; }
{ function format(root) { return () => root; } format(document); format(document); }
{ function format(value) { value; return this === undefined; } [format("use strict"), format("use strict")]; }
{
	function consume() {}
	function format(value) {
		consume()
		value.toString();
		return value;
	}
	[format(1), format(1)];
}
{ function square(value) { return value ** 2; } [square(-2), square(-2)]; }
{ function format(first, unit, ...rest) { return [first, unit, rest]; } [format(1, "px", 2), format(3, "px", 4, 5)]; }

// defaults across recursion
{ function walk(node, saved = node) { return node.next ? walk(node.next, saved) : saved.value; } [walk({value: 1, next: {value: 2}}), walk({value: 3, next: {value: 4}})]; }
{ const saved = {}; function walk(node, state = saved) { return node.next ? walk(node.next, state) : state; } walk(first); walk(second, undefined); }
{ function walk(node, saved = new Set()) { return node.next ? walk(node.next, saved) : saved; } [walk({next: {}}, 1), walk({}, 1)]; }
{ function walk(node, saved = new Set()) { return node.next ? walk(node.next, saved) : saved; } const results = [walk({next: {}}), walk({}, 1)]; [results[0] instanceof Set, results[1]]; }
{
	let current = 0;
	function walk(node, saved = current) {
		current++;
		return node.next ? walk(node.next, saved) : saved;
	}
	[walk({next: {}}), walk({})];
}
{ function walk(node, unit = "px") { return node.next ? walk(node.next, unit) : [node.value, unit]; } [walk({next: {value: 1}}), walk({value: 2})]; }
{ function walk(node, unit) { return node.next ? walk(node.next, unit) : [node.value, unit]; } [walk({next: {value: 1}}), walk({value: 2})]; }
{ function walk(node, unit = "px" as string) { return node.next ? walk(node.next, (unit as string)!) : [node.value, unit]; } walk(first); walk(second); }

// names of outer bindings
{ const value = 1; function format(value) { return value; } [format(value), format(value)]; }
{ const value = 1; function format({value}) { return value; } [format({value}), format({value})]; }
{ async function format(first, second = first) { return first + second; } format(1); format(2); }
{ function * format(first, second = first) { return first + second; } format(1); format(2); }

// arguments
{ const format = function inner(value) { return arguments[0]; }; [format(1), format(1)]; }
{ const format = function inner(value) { return (() => arguments[0])(); }; [format(1), format(1)]; }
{
	function outer(input) {
		const format = value => [value, arguments[0]];
		return [format(1), format(1)];
	}
	[outer(2), outer(3)];
}
{ const format = (first, second = first) => first ? format(0, undefined) : second; [format(1), format(2)]; }
{
	function outer(limit) {
		function format(value) {
			return () => value;
		}
		const callbacks = [format(limit), format(limit)];
		arguments[0] = 2;
		return callbacks.map(callback => callback());
	}
	outer(1);
}

// temporal dead zones
{
	let count = 0;
	function format(value) {
		count++;
		return value;
	}
	try { format(Point); } catch {}
	try { format(Point); } catch {}
	class Point {}
	count;
}
{
	function format(value) {
		return () => value;
	}
	const callbacks = [];
	for (var limit of [1, 2]) {
		callbacks.push(format(limit), format(limit));
	}
	callbacks.map(callback => callback());
}
{
	let count = 0;
	function format(first = second, second) {
		count++;
		return second;
	}
	try { format(undefined, 1); } catch {}
	try { format(undefined, 1); } catch {}
	count;
}
{ let count = 0; function format(value = limit) { count++; return value; } try { format(); } catch {} try { format(); } catch {} const limit = 1; count; }
{ let count = 0; function format({value = limit} = {}) { count++; return value; } try { format(); } catch {} try { format(); } catch {} const limit = 1; count; }
{ let count = 0; function format(value = Point) { count++; return value; } try { format(); } catch {} try { format(); } catch {} class Point {} count; }
{
	let count = 0;
	function format(value) {
		count++;
		return value;
	}
	try { invoke(); } catch {}
	const limit = 1;
	function invoke() {
		format(limit);
		format(limit);
	}
	count;
}
{
	let count = 0;
	switch (1) {
		case 0:
			const limit = 1;
			break;
		case 1:
			const format = value => { count++; return value; };
			try { format(limit); } catch {}
			try { format(limit); } catch {}
	}
	count;
}
{
	let count = 0;
	switch (1) {
		case 0:
			let limit = 1;
			break;
		case 1:
			const format = value => { count++; return value; };
			try { format(limit); } catch {}
			try { format(limit); } catch {}
	}
	count;
}
{
	let count = 0;
	switch (1) {
		case 0:
			class limit {}
			break;
		case 1:
			const format = value => { count++; return value; };
			try { format(limit); } catch {}
			try { format(limit); } catch {}
	}
	count;
}
{ switch (1) { case 0: function limit() { return 1; } break; case 1: const format = value => value(); [format(limit), format(limit)]; } }
{
	let count = 0;
	function outer(first = (() => {
		const format = value => { count++; return value; };
		try { format(second); } catch {}
		try { format(second); } catch {}
	})(), second) {}
	outer();
	count;
}
{
	let count = 0;
	try { throw {}; } catch ({first = (() => {
		const format = value => { count++; return value; };
		try { format(second); } catch {}
		try { format(second); } catch {}
	})(), second}) {}
	count;
}

// earlier parameters
{ function format(first, second = first) { first++; return [first, second]; } [format(1), format(2)]; }
{
	class Base {
		constructor(mutate) {
			mutate();
		}
	}
	class Point extends Base {
		constructor(first, second = first) {
			super(() => first++);
			this.values = [first, second];
		}
	}
	[new Point(1).values, new Point(2).values];
}
{
	function format(first, second = first) { // opening comment
	return second; } [format(1), format(2)];
}
{
	function format(first, second = first) { "custom"; // directive comment
	return second; } [format(1), format(2)];
}
{ function format(first, second = first) { /* body comment */ return second; } [format(1), format(2)]; }
{ function format(first = 1 as string | number, second = first as number) { return second.toFixed(); } [format(1), format(2)]; }
{ function format(value) { /* keep */ return value; } [format(1), format(1)]; }

// wrappers of TypeScript
{ function outer() { function format(value) { value as string; return this === undefined; } return [format("use strict"), format("use strict")]; } outer(); }
{ function outer() { function format(value) { value satisfies string; return this === undefined; } return [format("use strict"), format("use strict")]; } outer(); }
{ function outer() { function format(value) { value!; return this === undefined; } return [format("use strict"), format("use strict")]; } outer(); }
{ function outer() { function format(value) { (value as string)!; return this === undefined; } return [format("use strict"), format("use strict")]; } outer(); }
{ function outer() { function format(value) { return delete (value as any); } return [format(1), format(1)]; } outer(); }
{ function outer() { function format(value) { return delete (value satisfies number); } return [format(1), format(1)]; } outer(); }
{ function outer() { function format(value) { return delete (value!); } return [format(1), format(1)]; } outer(); }
{ function outer() { function format(value) { return delete ((value as any)!); } return [format(1), format(1)]; } outer(); }
{ function format(value = 1 as string | number) { return typeof value === "number" ? value.toFixed() : value.toUpperCase(); } [format(1), format(1)]; }
{ function format(value) { return value; } [(format as (value: number) => number)(1), (format as (value: number) => number)(1)]; }
{ function format({value}) { return value; } [format({value: 1} satisfies {value: number}), format({value: 1} satisfies {value: number})]; }
{
	function format(first = 0, second = first) { return second; }
	[
		(format as (first: number, second: number | undefined) => number)(1, undefined),
		(format as (first: number, second: number | undefined) => number)(2, undefined),
	];
}

// prototype keys
{ function format(__proto__) { return {__proto__}; } [format(1), format(1)]; }
{ const options = {}; function format(__proto__) { return {__proto__}; } [format(options), format(options)]; }
{ function format({value: __proto__}) { return {__proto__}; } [format({value: 1}), format({value: 1})]; }

// strictness of functions inside
{ function outer() { function format(value) { "use strict"; return value; } return [format(1), format(1)]; } outer(); }
{ function outer() { class Point { constructor(value) { this.value = value; } } return [new Point(1).value, new Point(1).value]; } outer(); }
{ function outer() { function format(value) { return function read() { "use strict"; return value; }; } return [format(1)(), format(1)()]; } outer(); }
{ function outer() { function format(value) { return class Inner { static value = value; }; } return [format(1).value, format(1).value]; } outer(); }

// declarations in blocks
{ function outer() { let results; { function format(value) { return value; } results = [format(1), format(1)]; } results.push(format(2)); return results; } outer(); }
{ function outer() { let results; if (true) { function format(value) { return value; } results = [format(1), format(1)]; } results.push(format(2)); return results; } outer(); }
{ function outer() { let results; switch (1) { case 1: function format(value) { return value; } results = [format(1), format(1)]; } results.push(format(2)); return results; } outer(); }
{ function outer() { "use strict"; { function format(value) { return value; } return [format(1), format(1)]; } } outer(); }
{ function outer() {  { const format = value => value; return [format(1), format(1)]; } } outer(); }
{ try { throw 1; } catch (limit) { const format = value => value; [format(limit), format(limit)]; } }
{
	function limit() { return 1; }
	function outer() {
		function format(value) { return () => value; }
		const callbacks = [format(limit), format(limit)];
		globalThis.limit = () => 2;
		return callbacks.map(get => get()());
	}
	outer();
}
{
	function outer() {
		function limit() { return 1; }
		function format(value) { return () => value; }
		const callbacks = [format(limit), format(limit)];
		{ function limit() { return 2; } }
		return callbacks.map(get => get()());
	}
	outer();
}
{
	function outer() {
		function format(value) { return value; }
		const first = format(1);
		{ function format(value) {  return value + 1; } }
		return [first, format(1)];
	}
	outer();
}
{
	function outer() {
		function format(value) { return value; }
		const first = format(1);
		{ function format(value) { "use strict"; return value + 1; } }
		return [first, format(1)];
	}
	outer();
}

// decorated classes
{ const Point = @decorate class { constructor(value) { this.value = value; } }; new Point(1); new Point(1); }
{ const Point = (@decorate class { constructor(value) { this.value = value; } }); new Point(1); new Point(1); }
{ const Point = (@decorate class { constructor(value) { this.value = value; } }) as any; new Point(1); new Point(1); }
{ const Point = @decorate class Inner { constructor(value) { this.value = value; } }; new Point(1); new Point(1); }

// calls inside removed defaults
{ function format(value = format(1)) { return value; } [format(1), format(1)]; }
{ function format(value = format(value)) { return value; } [format(1), format(1)]; }
{ function format({value = format({value: 1})}) { return value; } [format({value: 1}), format({value: 1})]; }

// private methods in class heritage
{
	class Outer {
		#format(value) { return class { static value = value; }; }
		run() {
			const first = this.#format(1);
			const second = this.#format(1);
			class Inner extends this.#format(2) {
				#format(value) { return value; }
				run() { return [this.#format(3), this.#format(4)]; }
			}
			return [first.value, second.value, Inner.value];
		}
	}
	new Outer().run();
}
{
	class Outer {
		#format(value) { return class { static value = value; }; }
		run() {
			const first = this.#format(1);
			const second = this.#format(1);
			class Inner extends this.#format(1) {
				#format(value) { return value; }
				run() { return [this.#format(3), this.#format(4)]; }
			}
			return [first.value, second.value, Inner.value];
		}
	}
	new Outer().run();
}
{
	class Outer {
		#format(value) { return class { static value = value; }; }
		run() {
			const first = this.#format(1);
			const second = this.#format(1);
			const Inner = class extends this.#format(2) {
				#format(value) { return value; }
				run() { return [this.#format(3), this.#format(4)]; }
			}
			return [first.value, second.value, Inner.value];
		}
	}
	new Outer().run();
}
{
	class Outer {
		#format(value) { return class { static value = value; }; }
		run() {
			const first = this.#format(1);
			const second = this.#format(1);
			const Inner = class extends this.#format(1) {
				#format(value) { return value; }
				run() { return [this.#format(3), this.#format(4)]; }
			}
			return [first.value, second.value, Inner.value];
		}
	}
	new Outer().run();
}

// parentheses and commas of arrows
{ const format = value => value; [format(1,), format(1,)]; }
{ const format = (value) => value; [format(1,), format(1,)]; }
{ const format = (value,) => value; [format(1,), format(1,)]; }
{ const format = (value = 1,) => value; [format(1,), format(1,)]; }
{ const format = async value => value; [format(1,), format(1,)]; }
{ const format = async (value,) => value; [format(1,), format(1,)]; }
{ const format = async (value = 1,) => value; [format(1,), format(1,)]; }
