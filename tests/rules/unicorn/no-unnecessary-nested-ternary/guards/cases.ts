// The upstream cases with type guards, which have a program of their own there: one per namespace.
declare const enabled: boolean;
declare const a: number, b: number, c: number;
declare function mutate(): void;

// valid
export namespace Case0 {
	interface First {radius: number} interface Second {side: number} declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case1 {
	type First = "a" | "b"; type Second = "b" | "c"; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case2 {
	type First = any; type Second = number; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case3 {
	type First = unknown; type Second = number; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case4 {
	type First = {kind?: "a"}; type Second = {kind?: "b"}; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case5 {
	type First = {kind: "a"} | {kind: "b"}; type Second = {kind: "b"} | {kind: "c"}; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case6 {
	type First = boolean & {readonly brand: unique symbol}; type Second = true; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case7 {
	type First = true & {readonly brand: unique symbol}; type Second = true; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case8 {
	type First = false & {readonly brand: unique symbol}; type Second = false; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case9 {
	type First = 0n; type Second = -0n; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case10 {
	declare const x: unknown; declare function first<T>(value: T): value is T & {kind: "a"}; declare function second<T>(value: T): value is T & {kind: "b"}; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case11 {
	declare const x: number | string; declare function first(value: unknown): value is number; declare function second(value: number): value is number; declare function second(value: string): value is string; declare function second(value: number | string): value is number | string; first(x) ? (x > 0 ? x : undefined) : (second(x) ? x : undefined);
}
// valid
export namespace Case12 {
	declare const x: unknown; declare function first(value: unknown): asserts value is string; declare function second(value: unknown): asserts value is number; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case13 {
	type First = {kind: "a"}; type Second = {kind: "b"}; declare const x: First | Second; function first(value: First | Second): value is First { mutate(); return value.kind === "a"; } declare function second(value: First | Second): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// valid
export namespace Case14 {
	type Target<T> = T extends string ? string : any; function example<T>(x: unknown, enabled: boolean, first: (value: unknown) => value is Target<T>, second: (value: unknown) => value is number) { return first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined); }
}
// valid
export namespace Case15 {
	type Target<T> = T extends string ? {kind: "a"} : any; function example<T>(x: unknown, enabled: boolean, first: (value: unknown) => value is Target<T>, second: (value: unknown) => value is {kind: "b"}) { return first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined); }
}
// valid
export namespace Case16 {
	type Target<T> = T extends string ? {kind: "a"} : any; function example<T>(x: unknown, enabled: boolean, first: (value: unknown) => value is Target<T> & {}, second: (value: unknown) => value is {kind: "b"}) { return first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined); }
}
// invalid
export namespace Case17 {
	type First = string; type Second = number; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// invalid
export namespace Case18 {
	type First = "a" | "b"; type Second = "c" | "d"; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// invalid
export namespace Case19 {
	type First = {kind: "a"; radius: number}; type Second = {kind: "b"; side: number}; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// invalid
export namespace Case20 {
	type First = {kind: "a"} | {kind: "b"}; type Second = {kind: "c"}; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// invalid
export namespace Case21 {
	type First = true; type Second = false; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// invalid
export namespace Case22 {
	type First = 1n; type Second = 2n; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// invalid
export namespace Case23 {
	type First = {kind: true}; type Second = {kind: false}; declare const x: unknown; declare function first(value: unknown): value is First; declare function second(value: unknown): value is Second; first(x) ? (enabled ? 1 : undefined) : (second(x) ? 2 : undefined);
}
// invalid
export namespace Case24 {
	declare const x: unknown;
	declare function first(value: unknown): value is 'first';
	declare function second(value: unknown): value is 'second';
	declare function third(value: unknown): value is 'third';
	first(x) ? a : (second(x) ? b : (third(x) ? a : c));
}
// invalid
export namespace Case25 {
	declare const x: unknown;
	declare function first(value: unknown): value is 'first';
	declare function second(value: unknown): value is 'second';
	declare function third(value: unknown): value is 'third';
	first(x) ? a : (second(x) ? c : (third(x) ? b : c));
}
// invalid
export namespace Case26 {
	declare const value: unknown;
	declare function first(value: unknown): value is string;
	declare function second(value: unknown): value is number;
	first(value) ? (enabled ? 1 : undefined) : (second(value) ? 2 : undefined);
}
