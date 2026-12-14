declare const foo: any;
export const cases = [
	<div onMouseOver={() => void 0} onFocus={() => void 0} />,
	<div onMouseOver={() => void 0} />,
	<div onMouseOver={() => void 0} onFocus={undefined} />,
	<div onMouseOver={() => void 0} onFocus={null} />,
	<div onMouseOver={null} />,
	<div onMouseOver={undefined} />,
	<div onMouseOut={() => void 0} />,
	<div onMouseOut={() => void 0} onBlur={foo} />,
	<div onMouseOver={foo} onMouseOut={foo} />,
	<div onMouseOver={foo} {...foo} />,
	<div {...{ onMouseOver: foo }} />,
	<div {...{ onMouseOver: foo }} onFocus={foo} />,
	<div onMouseEnter={foo} onMouseLeave={foo} />,
	<MyElement onMouseOver={foo} />,
	<x.div onMouseOver={foo} />,
];
