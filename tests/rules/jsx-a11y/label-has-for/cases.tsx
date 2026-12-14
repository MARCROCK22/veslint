declare const foo: any;
export const cases = [
	<div />,
	<label htmlFor="foo"><input /></label>,
	<label htmlFor="foo"><b><i><textarea /></i></b></label>,
	<label htmlFor="foo" />,
	<label><select /></label>,
	<label htmlFor={foo}><><input /></></label>,
	<label htmlFor={undefined}><input /></label>,
	<label htmlFor="foo"><x.input /></label>,
	<label htmlFor="foo">{<input />}</label>,
	<Label />,
];
