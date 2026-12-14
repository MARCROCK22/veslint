export const cases = [
	<div />,
	<div foo />,
	<th scope />,
	<th scope="row" />,
	<td scope />,
	<div scope={undefined} />,
	<div SCOPE="col" />,
	<Foo scope="bar" />,
	<div {...{ scope: 'x' }} />,
	<x.th scope="row" />,
];
