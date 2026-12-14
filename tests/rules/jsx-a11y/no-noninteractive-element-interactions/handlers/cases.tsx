declare const foo: any;
export const cases = [
	<p onClick={foo} />,
	<p onCopy={foo} />,
	<main onKeyDown={foo} />,
	<main onClick={foo} />,
	<li onClick={foo} role="button" />,
	<li onClick={foo} {...foo} />,
];
