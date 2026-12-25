class Reported {
	method() {}
	static field = 1;
}

class Fields {
	constructor() {}
	field = 1
	#secret = 2;
	in() {}
	static x = 1
	private hidden = 1;
	private secret() {}
	static async *generator() {}
}

class Names {
	#method() {}
	'quoted name' = 1;
}
class NumberName { a() {} 1.50 = 1; }
class NumberNameLines {
	a() {}
	1.50 = 1;
}
class Computed {
	a() {}
	['com' + 'puted'] = 1;
}
class Unknown {
	a() {}
	[Math.random()] = 1;
}
class EmptyName {
	a() {}
	'' = 1;
}
class SymbolName {
	a() {}
	[Symbol.iterator] = 1;
}
class BigName {
	a() {}
	10n = 1;
}

class Blocks {
	static { Blocks.a; }
	static a = 1;
	method() {}
}
class BlocksAndFields {
	static a = 1;
	method() {}
	static { Blocks.a; }
	static b = 1;
}
class BlocksOnly {
	method() {}
	static {}
}

class Comments {
	method() {} // a comment
	field = 1;
}
class Decorated {
	method() {}
	@dec field = 1;
}
class SameLine {
	method() {} field = 1;
}
class Continuation {
	instanceof() {}
	constructor() {}
	field = 1
}
class ContinuationIn {
	in() {}
	field = 1
}
class ContinuationSemicolon {
	in() {}
	field = 1;
	declared
}
class Accessors {
	get value() { return 1; }
	accessor field = 1;
	static accessor other = 2;
	private accessor third = 3;
}
abstract class Abstract {
	abstract method(): void;
	abstract field: string;
	abstract accessor other: string;
	[key: string]: any;
	constructor(overload: string);
	constructor(overload: any) {}
}
abstract class AbstractOnly {
	abstract method(): void;
	abstract field: string;
}
abstract class AbstractAccessor {
	abstract method(): void;
	abstract accessor other: string;
}
class Ordered {
	static a = 1;
	static {}
	static b() {}
	#c = 1;
	private d = 1;
	e = 1;
	constructor() {}
	#f() {}
	private g() {}
	h() {}
}
const expression = class {
    m() {}

    x = 1;
};
class Empty {}
declare class Ambient {
	method(): void;
	protected field: number;
}
declare function dec(...values: any[]): any;
export default class {
	method() {
		return class {
			inner() {}
			static x = 1;
		};
	}
	field = 1;
}
