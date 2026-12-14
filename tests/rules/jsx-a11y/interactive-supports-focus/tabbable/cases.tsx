declare const foo: any;
export const cases = [
	<div role="button" onClick={foo} />,
	<div role="Button" onClick={foo} />,
	<div role="menuitem" onClick={foo} />,
	<div role="checkbox" onKeyUp={foo} />,
	<div role="checkbox" onKeyUp={foo} tabIndex={-1} />,
];
