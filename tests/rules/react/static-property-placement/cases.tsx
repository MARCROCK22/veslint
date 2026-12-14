declare const React: any, createReactClass: any;

// Reported.
export class A extends React.Component {
	static get propTypes() { return {}; }
	static get defaultProps() { return {}; }
	static displayName() { return 'x'; }
	render() { return <div />; }
}
(A as any).contextType = {};
A.childContextTypes = {};
export class B extends React.Component { render() { return <div />; } }
B.propTypes = {};
B.displayName = 'B';
// Not reported.
export class C extends React.Component {
	static propTypes = {};
	static displayName = 'C';
	static get other() { return 1; }
	render() { return <div />; }
}
C.other = 1;
export class D { static get propTypes() { return {}; } }
export const E = createReactClass({ propTypes: {} });
export const F: any = () => <div />;
F.propTypes = {};
