declare const a: boolean, b: boolean;
declare namespace JSX { interface IntrinsicElements { [name: string]: unknown } }
declare const Component: (() => null) | undefined;
declare const N: {Item: () => null};
function first(value: string | undefined) {
	if (a) return <div title="ñ">{value}</div>;
	if (b) return <div title="ñ">{value}</div>;
	if (value) return <b>{value}</b>;
	if (b) return <b>{value}</b>;
	if (a) return <N.Item />;
	if (b) return <N.Item />;
	if (Component) return <Component />;
	if (b) return <Component />;
	return null;
}
// The test of the rule that calls the linter itself with JSX.
declare function Values(properties: {value: {nested: number}}): null;
function run(first: boolean, second: boolean) {
	if (first) {
		return <Values value={{nested: 1}} />;
	}
	if (second) {
		return <Values value={{nested: 1}} />;
	}
}
