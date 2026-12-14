declare const React: any, createReactClass: any, x: any, next: any;

// Reported.
export class A extends React.Component {
	m1() { this.setState({ a: this.state.a + 1 }); }
	m2() { const { state } = this as any; this.setState({ a: state.a }); }
	m3() { const a = this.state.a; this.setState({ a: a + 1 }); }
	m4() { const s = this.state; this.setState({ a: s.a }); }
	next() { return this.state.a; }
	m5() { this.setState({ a: next() }); }
	m6() { this.setState(this.state, () => this.state); }
	m7() { const { state } = this; this.setState({ a: state }); }
}
export const B = createReactClass({ m: function () { this.setState({ a: !this.state.a }); } });
// Not reported.
export class C extends React.Component {
	m1() { this.setState((state: any) => ({ a: state.a + 1 })); }
	m2() { this.setState({ a: 1 }, () => { x(this.state.a); }); }
	m3() { const a = this.state.a; x(a); this.setState({ a: 1 }); }
}
export class D { state: any; m() { (this as any).setState({ a: this.state.a }); } }
