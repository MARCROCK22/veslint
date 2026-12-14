declare const Comp: any, foo: any;

export const list = [
	<Comp a={() => {}} b={foo.bind(1)} c={function () {}} ref={foo.bind(1)} />,
	<div a={() => {}} b={foo.bind(1)} c={function () {}} />,
];
