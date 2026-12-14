declare const React: any, createReactClass: any, x: any;

// Reported.
export class A extends React.Component {
	m() { this.setState({}); x(() => { this.setState((s: any) => s); }); }
	f = () => this.setState({});
	render() { return <div onClick={() => this.setState({})} />; }
}
export const B = createReactClass({ m() { this.setState({}); }, render() { return <div />; } });
// Not reported.
export class C extends React.Component { m() { x.setState({}); const { setState } = this as any; setState({}); } }
export class D { m() { (this as any).setState({}); } setState() { this.setState(); } }
