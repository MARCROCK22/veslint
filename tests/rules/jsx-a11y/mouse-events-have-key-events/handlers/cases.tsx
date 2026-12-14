declare const foo: any;
export const cases = [
	<div onMouseOver={foo} onMouseEnter={foo} />,
	<div onMouseOver={foo} />,
	<div onMouseOut={foo} />,
	<div onMouseEnter={foo} onFocus={foo} />,
];
