export {};
declare const name: string, stack: string, cause: unknown, errors: Error[], cond: boolean, kind: string, key: string;
declare function run(value?: unknown): any;

// Direct writes.
new Error().name = name;
Error('a').stack = stack;
(new TypeError() as Error).cause = cause;
(<any>new AggregateError([])).errors = errors;
new RangeError()!['name'] = name;
new Error()[`stack`] += stack;
new Error()['na' + 'me'] = name;
new Error()[(run(), 'name')] = name;
(new Error() as any).errors = errors;
(new Error() as any).name++;
--(new Error() as any).name;
new SuppressedError(1, 2, 'é').name = name;
new globalThis.Error().name = name;

// Object.assign.
Object.assign(new Error(), {name, stack, cause, errors, code: 1, name() {}, ['cause']: 1, get stack() { return ''; }});
Object.assign(new AggregateError([]) as any, {errors}, run(), {...{name}}, {'name': name, 0: 1});
Object?.assign(new Error(), {name});
Object.assign?.(new Error(), {name});
Object['assign'](new Error(), {name});
Object.assign(...[new Error()], {name});

// What a variable is known to be.
{
	let a: any = new Error(), b: any = new AggregateError([]), c: any;
	a.name = 1;
	b.errors = a.errors = [];
	c.name = 1;
	c = new Error() satisfies Error;
	c.name = 1;
	c ??= new Error();
	c.name = 2;
	c = b;
	c.name = 3;
	Object.assign(b, {errors, name});
	(b) = new Error();
	b.errors = [];
	(b as any) = new AggregateError([]);
	(b! as any).errors = [];
	[a] = [1];
	a.name = 4;
}
{
	var v: any = new Error();
	{
		var v: any = new AggregateError([]);
		v.errors = 1;
	}
	v.errors = 2;
	if (cond) {
		v = {};
		v.name = 1;
	}
	v.name = 2;
}
function outer(e: any = new Error()) {
	e.name = 1;
	let known: any = new Error();
	const later = () => {
		known.name = 1;
		known = new AggregateError([]);
		known.errors = 1;
	};
	known.name = 2;
	known.errors = 2;
	function other() {
		known = undefined;
	}
	known.name = 3;
	return [later, other];
}
switch (kind) {
	case 'a':
		let s: any = new Error();
		s.name = 1;
	case 'b':
		s.name = 2;
		{
			s.name = 3;
		}
}
for (let i: any = new Error(), j: any; cond; i.name++) {
	i.name = 1;
	j = new Error();
	j.name = 1;
}
for (const w of [run(new Error())]) w.name = 1;
class A {
	static {
		let e: any = new Error();
		e.name = 1;
		this.e = e;
	}
	static e: any;
	e: any = new Error();
	m() {
		this.e.name = 1;
		const e = new Error();
		return () => { e.name = 'x'; };
	}
}
const arrow = (e: any = new Error()) => (e = new Error(), e.name = 1);
let last: any = new Error();
for (last of (last.name = 1, [1])) last.name = 2;
let update: any = new Error();
update.name++, update++, update.name++;
function shadow(Error: any, Object: any) {
	new Error().name = 1;
	Object.assign(new TypeError(), {name});
}
