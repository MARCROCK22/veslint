declare const Foo: any, x: any;

export const list = [
	// Reported.
	<a href="javascript:" />,
	<a href="JavaScript:void(0)" />,
	<a href=" 	j
a
v	ascript:alert()" />,
	// Not reported.
	<a href={'javascript:'} />,
	<a href={`javascript:`} />,
	<a href="javascript" />,
	<a href="https://a.b/javascript:" />,
	<a href={x} />,
	<a HREF="javascript:" />,
	<Foo href="javascript:" />,
	<a href />,
];
