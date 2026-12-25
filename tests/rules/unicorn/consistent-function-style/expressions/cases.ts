declare const items: number[];

// Reported, with a suggestion.
items.map(value => value);
items.map((value): number => value);
items.map(async value => value);
items.map(value => ({ value }));
items.map(value => (value, 1));
items.map(value => {
	return value;
});
items.map(value => value as unknown);
items.reduce((total, value) => total + value, 0);

// Reported, without a suggestion.
items.map(<T,>(value: T) => value);
items.map(value => /* comment */ value);
items.map(value => (/* comment */ value));
items.map((value = (this as any).value) => value);
class Service {
	method(): number[] {
		return items.map(value => (this as any).parse(value));
	}
}
new Promise(resolve => resolve(1));

// Reported.
const variable = (): void => {};
let reassigned = (): void => {};
reassigned = variable;
[reassigned] = [variable];
const typed: () => void = () => {};
export const exported = (): void => {};
export const other = 1, second = (): void => {};
export default (): void => {};
const object = {
	method(): void {},
	*generator(): Generator<number> {},
	arrow: (): void => {},
};
function declaration(): void {}

// Not reported.
(() => {})();
class Fields {
	arrow = (): void => {};
}
const { parse = () => {} } = {} as { parse?: () => void };
