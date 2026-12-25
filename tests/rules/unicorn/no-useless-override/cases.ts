export {};
class Base {
	same(...args: number[]) { return args.length; }
	other(...args: string[]) { return args.length; }
	typed(...args: unknown[]): unknown { return args; }
	generic<T>(...args: T[]): T | undefined { return args[0]; }
	withThis(this: Base, ...args: number[]) { return args; }
	guard(...args: [unknown]): args is [string] { return true; }
	protected hidden(...args: number[]) { return args.length; }
	/** @protected */
	documented(...args: number[]) { return args.length; }
	/** Tells. @public */
	described(...args: number[]) { return args.length; }
	fixed(first: number, ...args: number[]) { return first; }
	over(...args: string[]): number;
	over(...args: number[]): string;
	over(...args: any[]): any { return args; }
	static make(...args: number[]) { return args.length; }
	static length2(...args: number[]) { return args.length; }
	field = (...args: number[]) => args.length;
	['computed'](...args: number[]) { return args.length; }
	[Symbol.iterator](...args: number[]) { return [][Symbol.iterator](); }
	42(...args: number[]) { return args.length; }
	async later(...args: number[]) { return args.length; }
}
const computed = 'computed';
class Child extends Base {
	before = 1
	same(...args: number[]) { return super.same(...args); }
	override other(...values: string[]) { return super['other'](...values); }
	typed(...args: unknown[]) { return super.typed(...args); }
	generic(...args: any[]) { return super.generic(...args); }
	withThis(...args: number[]) { return super.withThis(...args); }
	guard(...args: [unknown]) { return super.guard(...args); }
	hidden(...args: number[]) { return super.hidden(...args); }
	documented(...args: number[]) { return super.documented(...args); }
	described(...args: number[]) { return (super.described(...args)); }
	fixed(...args: [number, ...number[]]) { return super.fixed(...args); }
	over(...args: any[]): any { return super.over(...args); }
	static make(...args: number[]) { return super.make(...args); }
	static length2(...args: number[]) {
		// Kept.
		return super.length2(...args);
	}
	[computed](...args: number[]) { return super.computed(...args); }
	[Symbol.iterator](...args: number[]) { return super[Symbol.iterator](...args); }
	42(...args: number[]) { return super[42](...args); }
	later(...args: number[]) { return super.later(...args); }
}
class Fields extends Base {
	first = 1
	same(...args: number[]) { return super.same(...args); }
	['computed'](...args: number[]) { return super.computed(...args); }

	second: number
	later(...args: number[]) { return super.later(...args); }
	*items() {}

	third
	other(...args: string[]) { return super.other(...args); }
	last() {}
}
class Last extends Base {
	first = 1
	same(...args: number[]) { return super.same(...args); }
}
class Others extends Base {
	same(...args: string[] & number[]) { return super.same(...args); }
	other(...args: string[]) { return super.same(...args as any); }
	typed(...args: unknown[]) { super.typed(...args); return undefined; }
	public hidden(...args: number[]) { return super.hidden(...args); }
	described(first: number) { return super.described(first); }
	static make(...args: number[]) { return super.make(...args, 1); }
	async later(...args: number[]) { return super.later(...args); }
	get field2() { return 1; }
	field(...args: number[]) { return super.field(...args); }
}
class Twice extends Base {
	same(): number;
	same(...args: number[]): number;
	same(...args: number[]) { return super.same(...args); }
	static make = 1;
	other(...args: string[]) { return super.other(...args); }
	[Math.random()]() {}
}
class Grandchild extends Child {
	same(...args: number[]) { return super.same(...args); }
	['other'](...args: string[]) { return super.other?.(...args); }
	described(...args: number[]) { return super.described<number>(...args); }
	constructor(...args: []) { return super(...args); }
}
const Expression = class extends Base {
	same(...args: number[]) { return super.same(...args); }
};
class NoSuper { same(...args: number[]) { return super.same(...args); } }
