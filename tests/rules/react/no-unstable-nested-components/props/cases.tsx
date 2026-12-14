declare const Comp: any;

export function A() {
	const B = () => <div />;
	return <><B /><Comp footer={() => <div />} Header={function () { return <div />; }} config={{ M: () => <div /> }} /></>;
}
