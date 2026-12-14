declare const foo: any;
export const cases = [
	<select onBlur={foo} />,
	<select onChange={foo} />,
	<select onChange={foo} onBlur={foo} />,
	<select onChange />,
	<option onChange={foo} />,
	<select {...foo} />,
	<select {...{ onChange: foo }} />,
	<input onChange={foo} />,
	<Select onChange={foo} />,
];
