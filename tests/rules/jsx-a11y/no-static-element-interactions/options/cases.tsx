declare const foo: any;
export const cases = [
	<div onClick={foo} />,
	<div onKeyDown={foo} />,
	<div onCopy={foo} />,
	<div onClick={foo} role={foo} />,
	<div onClick={foo} role={foo ? 'button' : 'link'} />,
	<div onClick={foo} role={foo ? foo : 'link'} />,
	<div onClick={foo} role={undefined} />,
	<div onClick={foo} role={'foo'} />,
	<div onClick={foo} role="foo" />,
	<div onClick={foo} role />,
];
