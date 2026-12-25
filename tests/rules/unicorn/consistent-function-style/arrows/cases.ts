type Transform = (value: number) => number;
declare const items: number[];
declare const target: { on(name: string, callback: (this: Window, event: Event) => void): void };

// Reported.
function declaration(value: number): number {
	return value;
}
const expression = function (value: number): number {
	return value;
};
const typed: Transform = function (value) {
	return value;
};
let reassigned = function (value: number): number {
	return value;
};
reassigned = declaration;
export function exported(): void {}
export const exportedExpression = function named(): void {};
export default function (): void {}
const object = {
	method(value: number): number {
		return value;
	},
	property: function (value: number): number {
		return value;
	},
	async ['computed'](): Promise<void> {},
};
const result = expression(1) > 1 ? function (): void {} : undefined;
const parenthesized = (function (): void {});
const asserted = function (): void {} as () => void;

// Reported, with a suggestion.
items.map(function (value) {
	return value;
});
items.map(async function (value: number, index = 0): Promise<number> {
	return value + index;
});
items.map(function ({}, [], ...rest: unknown[]) {
	return rest;
});
items.map(function (é) {
	return '😀' + é;
});
items?.map(function (value) {
	return function () {
		return value;
	};
});

// Reported, without a suggestion.
items.map(function named(value) {
	return value;
});
items.map(function <T>(value: T) {
	return value;
});
items.map(function (value) {
	return [value, arguments];
});
items.map(function (value) {
	// A comment.
	return value;
});
items.map(function (this: unknown, value: number) {
	return value;
});
items.map(function (value) {
	return new.target ?? value;
});
items.map(function (value) {
	return eval('value');
});
target.on('load', function (event) {
	this.dispatchEvent(event);
});
new Promise(function (resolve) {
	resolve(1);
});
items.map(function (value) {
	return value;
} as (value: number) => number);

// Not reported.
function overloaded(value: string): string;
function overloaded(value: number): number;
declare function declared(): void;
function* generator(): Generator<number> {
	yield 1;
}
(function (): void {})();
new (function (): void {} as any)();
new (function (): void {})();
class Service {
	property = function (): void {};
	method(): void {}
	accessor field = function (): void {};
	get getter(): number {
		return 1;
	}
}
const accessors = {
	get value(): number {
		return 1;
	},
	set value(value: number) {},
};
const { fallback = function (): void {} } = {} as { fallback?: () => void };
function defaults(callback = function (): void {}): void {}
namespace Inner {
	export function inNamespace(): void {}
	export const constant = function (): void {};
}
