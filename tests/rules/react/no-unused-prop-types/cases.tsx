declare const React: any, PropTypes: any, createReactClass: any, Other: any, x: any;

// Reported.
export class A extends React.Component {
	static propTypes = { a: PropTypes.string, b: PropTypes.string, s: PropTypes.shape({ t: PropTypes.number, u: PropTypes.number }), list: PropTypes.arrayOf(PropTypes.shape({ id: PropTypes.any })) };
	render() { return <div>{this.props.a}{this.props.s.t}</div>; }
}
export function B({ a }: any) { return <div>{a}</div>; }
B.propTypes = { a: PropTypes.string, 'b-c': PropTypes.string, d: PropTypes.oneOfType([PropTypes.string, PropTypes.shape({ e: PropTypes.string })]) };
type P = { a: string; unused: number; n: { used: string; other: string } };
export const C = (props: P) => <div>{props.a}{props.n.used}</div>;
interface IP { a: string; b: string }
export const D = ({ a }: IP) => <div>{a}</div>;
export const E = createReactClass({ propTypes: { z: PropTypes.any }, render() { return <div />; } });
export class F extends React.Component {
	static propTypes = { old: PropTypes.any, next: PropTypes.any, snap: PropTypes.any, none: PropTypes.any };
	componentDidUpdate(prevProps: any) { x(prevProps.old); }
	shouldComponentUpdate(nextProps: any) { return nextProps.next; }
	getSnapshotBeforeUpdate({ snap }: any) { return snap; }
	render() { return <div />; }
}
// Not reported.
export class G extends React.Component {
	static propTypes = { a: PropTypes.string };
	render() { return <div {...this.props} />; }
}
export function H({ ...rest }: any) { return <div {...rest} />; }
H.propTypes = { a: PropTypes.string };
export function I(props: any) { const { a } = props; return <div>{a}</div>; }
I.propTypes = { a: PropTypes.string, ...Other };
export function J(props: { a: string }) { x(props); return <div>{props['a']}</div>; }
