declare const a: any, p: any;

export const links = [
	<a {...p} />,
	<a {...p} target="_blank" />,
	<a {...p} rel="noreferrer" />,
	<a rel="noreferrer" {...p} />,
	<a {...p} target="_blank" href="/a" />,
	<a {...p} href="/a" rel="noreferrer" target="_self" />,
	<form target="_blank" action="http://a.b" />,
	<form target="_blank" action={a} rel="noopener" />,
	<form target="_blank" action={a} rel="noreferrer" />,
	<form target="_blank" action="/a" />,
	<form {...p} action={a} />,
];
