declare const props: any;
export const cases = [
	<meta />,
	<meta charSet="UTF-8" aria-hidden="false" />,
	<meta role="x" aria-hidden aria-foo ARIA-LABEL="a" {...props} />,
	<script role="script" />,
	<div aria-hidden role="x" />,
	<Meta aria-hidden />,
	<html aria-hidden />,
	<title {...{ 'aria-hidden': true }} />,
	<svg aria-hidden />,
];
