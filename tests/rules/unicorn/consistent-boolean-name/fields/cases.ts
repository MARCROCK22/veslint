import { helper } from './values';
declare const progress: number;
declare const key: string;

class Task {
	completed = true;
	isCompleted = true;
	hasText = 'a';
	static ready = progress > 1;
	declare declared: boolean;
	readonly isReadonly: string = 'a';
	optional?: boolean;
	#hidden = true;
	#isHidden = 'a';
	accessor open = true;
	accessor isOpen = 'a';
	'string key' = true;
	'isString' = 'a';
	['computed'] = true;
	[key] = true;
	arrow = () => true;
	isArrow = () => 'a';
	isLate: string;
	isTitle() {
		return 'a';
	}
	ready() {
		return true;
	}
	async loaded() {
		return true;
	}
	async isLoaded() {
		return 'a';
	}
	*isGenerated() {
		yield true;
	}
	get enabled() {
		return true;
	}
	get isEnabled() {
		return 'a';
	}
	get isPromise() {
		return Promise.resolve(true);
	}
	set flagged(on: boolean) {}
	set isFlagged(on: string) {}
	static active(): boolean {
		return true;
	}
	#check() {
		return true;
	}
	'quoted'() {
		return true;
	}
	['isComputed']() {
		return 'a';
	}
	overload(a: string): boolean;
	overload(a: number): boolean;
	overload(a: unknown) {
		return true;
	}
	isOverload(a: string): boolean;
	isOverload(a: number): string;
	isOverload(a: unknown): any {
		return true;
	}
	constructor(public visible: boolean, private readonly hasLabel: string, protected isShown = true, plain: boolean) {
		this.isLate = '';
	}
}
class Child extends Task {
	override completed = false;
	override ready() {
		return true;
	}
}
abstract class Base {
	abstract flagged: boolean;
	abstract isText: string;
	abstract accessor enabled: boolean;
	abstract check(): boolean;
	abstract isCheck(): string;
	abstract get getter(): boolean;
	get isPair(): boolean {
		return true;
	}
	set isPair(on: boolean) {}
}
declare class Ambient {
	flagged: boolean;
	isText: string;
	check(): boolean;
	isCheck(): string;
}
interface Shape {
	flagged: boolean;
	isText: string;
	optional?: boolean;
	readonly 'quoted': boolean;
	callable: () => boolean;
	isCallable: () => string;
	check(): boolean;
	isCheck(): string;
	isMaybe?(): boolean;
	maybe?(): boolean;
	get getter(): boolean;
	set setter(on: boolean);
	(open: boolean): void;
	[index: string]: unknown;
}
type Literal = { flagged: boolean; isText: string; check(): Promise<boolean>; isPromise(): Promise<string> };

const flagged = true;
const task = {
	completed: true,
	isCompleted: true,
	hasText: 'a',
	flagged,
	isTitle: () => 'a',
	ready: () => true,
	async loaded() {
		return true;
	},
	isMethod() {
		return 'a';
	},
	method() {
		return true;
	},
	get enabled() {
		return true;
	},
	get isEnabled() {
		return 'a';
	},
	set isSetter(on: string) {},
	'quoted-key': true,
	isQuoted: function () {
		return helper();
	},
	[key]: true,
	['isComputed']: 'a',
	1: true,
	__proto__: null,
	...{ spread: true },
};
const { completed: isRenamed = 'a', ...others } = task;
({ completed: task.completed } = task);
export default { exported: true, isExported: 'a' };
export { others, isRenamed };
