declare const a: any;

export const links = [
	<a target="_blank" href="http://a.b" />,
	<a target="_blank" href="http://a.b" rel="noopener" />,
	<a target="_blank" href="http://a.b" rel />,
	<a target="_blank" href="http://a.b" rel="x" />,
	<a target="_blank" href={a} />,
	<form target="_blank" action="http://a.b" rel="noopener" />,
];
