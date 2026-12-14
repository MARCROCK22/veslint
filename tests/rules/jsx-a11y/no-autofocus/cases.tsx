export const cases = [
	<div />,
	<div autofocus />,
	<div autoFocus />,
	<input autoFocus="true" />,
	<input autoFocus={undefined} />,
	<input autoFocus={false} />,
	<input {...{ autoFocus: true }} />,
	<Foo bar autoFocus />,
];
