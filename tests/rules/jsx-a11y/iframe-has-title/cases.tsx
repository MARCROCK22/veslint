declare const foo: any;
export const cases = [
	<div />,
	<iframe title="Unique title" />,
	<iframe title={foo} />,
	<iframe />,
	<iframe title />,
	<iframe title="" />,
	<iframe title={''} />,
	<iframe title={42} />,
	<iframe title="true" />,
	<iframe title={`${foo}`} />,
	<iframe title={``} />,
	<iframe {...foo} />,
	<iframe title={foo ? 'a' : ''} />,
	<FooComponent />,
];
