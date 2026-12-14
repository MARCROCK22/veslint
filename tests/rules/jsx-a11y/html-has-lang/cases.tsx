declare const foo: any;
export const cases = [
	<div />,
	<html lang="en" />,
	<html lang={foo} />,
	<html lang />,
	<html />,
	<html lang="" />,
	<html lang={undefined} />,
	<html {...foo} />,
	<html {...{ lang: 'en' }} />,
	<html LANG="en" />,
	<HTML />,
];
