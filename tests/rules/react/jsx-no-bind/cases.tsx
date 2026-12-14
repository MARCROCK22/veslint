declare const React: any, Comp: any, foo: any, p: any;

// Reported.
export class A extends React.Component {
	render() {
		const bound = this.m.bind(this);
		const arrow = () => {};
		const func = function () {};
		const cond = foo ? () => {} : foo.bind(1);
		return <>
			<div onClick={this.m.bind(this)} />
			<div onClick={() => {}} />
			<div onClick={function () {}} />
			<div onClick={bound} />
			<Comp onClick={arrow} {...p} />
			<Comp onClick={func} />
			<Comp onClick={cond} />
			<Comp onClick={foo ? () => {} : null} />
			<Comp ref={(c: any) => { foo(c); }} />
			<Comp onClick={foo.a.b.bind()} />
		</>;
	}
}
export function B() {
	function declared() {}
	return <Comp onClick={declared} a:b={() => {}} />;
}
// Not reported.
const outside = () => {};
export function C(props: any) {
	const called = foo(() => {});
	let { handler } = props;
	return <Comp onClick={outside} onKey={called} other={handler} render={props.x} {...{ a: () => {} }} key="a" b />;
}
