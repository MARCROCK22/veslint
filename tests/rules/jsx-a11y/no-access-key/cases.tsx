declare const foo: any;
export const cases = [
	<div />,
	<div accessKey="h" />,
	<div accesskey="h" />,
	<div accessKey={foo} />,
	<div accessKey />,
	<div accessKey="" />,
	<div accessKey={undefined} />,
	<div accessKey={`${undefined}`} />,
	<div {...{ accessKey: 'h' }} />,
	<Foo accessKey={'h'} />,
];
