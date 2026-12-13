declare const React: any, createReactClass: any, x: any;

// Reported.
export class A extends React.Component {
	state: any;
	constructor(props: any) {
		super(props);
		this.state = { a: 1 };
		x(() => { this.state.a = 2; });
		x(this.state.b = 1);
	}
	m() {
		this.state = {};
		this.state.a = 1;
		this.state.a.b.c = 2;
		this.state.a++;
		--this.state['b'];
		this.state.a += 1;
		delete this.state.a;
		(this.state as any).c = 1;
	}
	render() { this.state.x = 1; return <div />; }
}
export const B = createReactClass({ m() { this.state.a = 1; }, render() { return <div />; } });
// Not reported.
export class C extends React.Component {
	state = { a: 1 };
	m(state: any) { state.a = 1; const { a } = this.state; return this.state.a === a; }
	render() { return <div />; }
}
export class D { state: any; m() { this.state.a = 1; } }
