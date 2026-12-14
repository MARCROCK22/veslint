declare const React: any, createReactClass: any, Comp: any, x: any;

// Reported.
export class A extends React.Component {
	state = { a: 1, b: 2, 'c-d': 3, ['e']: 4, 5: 6, [x]: 7, f() {} };
	m() { this.setState({ g: 1, b: 2 }); this.setState((s: any) => ({ h: s.b })); }
	render() { return <div>{this.state.a}</div>; }
}
export class B extends React.Component {
	constructor(props: any) { super(props); this.state = { a: 1, b: 1, c: 1 }; }
	m() { const state = this.state; const { state: { b } } = this as any; return [state.a, b]; }
	render() { return <div />; }
}
export const C = createReactClass({ getInitialState() { return { a: 1, b: 1 }; }, render() { return <div>{this.state.a}</div>; } });
export class D extends React.Component {
	state = { a: 1, b: 1, c: 1 };
	static getDerivedStateFromProps(props: any, state: any) { return state.a; }
	shouldComponentUpdate(nextProps: any, nextState: any) { return nextState.b; }
	render() { return <div />; }
}
// Not reported.
export class E extends React.Component { state = { a: 1 }; render() { return <Comp {...this.state} />; } }
export class F extends React.Component { state = { a: 1 }; render() { return <div>{this.state[x]}</div>; } }
export class G extends React.Component { state = { a: 1 }; m() { x(this.state); } }
export class H extends React.Component { state = { a: 1 }; m = () => { const { ...rest } = this.state; return rest.a; }; }
export class I { state = { a: 1 }; }
