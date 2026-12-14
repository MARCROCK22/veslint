declare const foo: any;
export const cases = [
	<h1 />,
	<h2></h2>,
	<h3>Foo</h3>,
	<h4>{foo}</h4>,
	<h5>{undefined}</h5>,
	<h6><Bar aria-hidden /></h6>,
	<h1><Bar /></h1>,
	<h1 dangerouslySetInnerHTML={{ __html: 'foo' }} />,
	<h1 children={foo} />,
	<h1 aria-hidden />,
	<h1 aria-hidden="false" />,
	<h7 />,
	<Heading />,
	<h1><input type="hidden" /></h1>,
];
