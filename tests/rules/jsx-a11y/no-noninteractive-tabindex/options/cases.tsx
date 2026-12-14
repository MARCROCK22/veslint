declare const foo: any;
export const cases = [
	<div role="tabpanel" tabIndex="0" />,
	<div role="Tabpanel" tabIndex="0" />,
	<article tabIndex="0" />,
	<div tabIndex="0" />,
	<div role={foo} tabIndex="0" />,
	<div role={undefined} tabIndex="0" />,
	<div role={'article'} tabIndex="0" />,
	<div role="article" tabIndex="0" />,
	<div role={foo ? 'button' : 'article'} tabIndex="0" />,
	<div role={foo ? foo : 'article'} tabIndex="0" />,
	<div role tabIndex="0" />,
	<div {...{ role: foo }} tabIndex="0" />,
	<div {...{ role: 'x' }} tabIndex="0" />,
];
