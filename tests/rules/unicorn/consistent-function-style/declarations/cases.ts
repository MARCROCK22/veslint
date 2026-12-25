declare const items: number[];

// Reported.
const arrow = (value: number): number => value;
const expression = function (value: number): number {
	return value;
};
const generator = function* (): Generator<number> {
	yield 1;
};
export const exported = (value: number): number => value;
const object = {
	arrow: (): void => {},
	property: function (): void {},
	method(): void {},
	nested: { deep: (): void => {} },
};
const list = [(): void => {}];
const higher = (first: number) => (second: number) => first + second;
var twice = (): void => {};
var twice = (): void => {};

// Not reported.
items.map(value => value);
let reassigned = (): void => {};
reassigned = arrow;
const typed: () => void = () => {};
function declaration(): void {}
export function exportedDeclaration(): void {}
// The default export has no role without its own option, but the one of its function.
export default (value: number): number => value;
