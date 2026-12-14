declare const React: any, PropTypes: any, createReactClass: any, rest: any;

// Reported.
export class A extends React.Component {
	static propTypes = { a: PropTypes.string, b: PropTypes.string.isRequired };
	static defaultProps = { a: '', b: '', c: '', 'd-e': 1 };
	render() { return <div />; }
}
export function B(props: any) { return <div>{props.a}</div>; }
B.propTypes = { a: PropTypes.shape({ x: PropTypes.number }).isRequired };
B.defaultProps = { a: {}, z: 1 };
export const C = createReactClass({
	propTypes: { a: PropTypes.string },
	getDefaultProps() { return { b: 1 }; },
	render() { return <div />; },
});
type P = { a: string; b?: number };
export function D(props: P) { return <div>{props.a}</div>; }
D.defaultProps = { a: 'x', b: 1, c: 2 };
// Not reported.
export class E extends React.Component {
	static propTypes = { a: PropTypes.string, ...rest };
	static defaultProps = { b: 1 };
	render() { return <div />; }
}
export function F(props: any) { return <div>{props.a}</div>; }
F.propTypes = { a: PropTypes.string };
F.defaultProps = { a: '', ...rest };
