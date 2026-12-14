declare const React: any, PropTypes: any, createReactClass: any, rest: any;

// Reported.
export class A extends React.Component {
	static propTypes = { a: PropTypes.string, b: PropTypes.string.isRequired, c: PropTypes.number };
	static defaultProps = { c: 1 };
	render() { return <div />; }
}
export function B({ a, b }: any) { return <div>{a}{b}</div>; }
B.propTypes = { a: PropTypes.string, b: PropTypes.string };
B.defaultProps = { a: '' };
type P = { a?: string; b: string };
export function C(props: P) { return <div>{props.a}</div>; }
export const D = createReactClass({ propTypes: { a: PropTypes.string }, render() { return <div />; } });
export const E = React.memo(({ a }: { a?: string }) => <div>{a}</div>);
// Not reported.
export function F(props: any) { return <div>{props.a}</div>; }
F.propTypes = { a: PropTypes.string };
F.defaultProps = { ...rest };
export function G(props: any) { return <div>{props.a}</div>; }
G.propTypes = { ...rest };
