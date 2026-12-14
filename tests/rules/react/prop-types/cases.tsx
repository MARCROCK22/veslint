declare const React: any, PropTypes: any, createReactClass: any, Other: any, x: any;

// Reported.
export function A(props: any) { return <div>{props.a}{props.b.c}{props['d']}{props?.e}</div>; }
export const B = ({ a, b: { c }, d = 1, ...rest }: any) => <div {...rest}>{a}{c}{d}</div>;
export class C extends React.Component {
	static propTypes = { a: PropTypes.string, s: PropTypes.shape({ t: PropTypes.number }), o: PropTypes.objectOf(PropTypes.string) };
	componentDidUpdate(prevProps: any) { x(prevProps.old); }
	static getDerivedStateFromProps(nextProps: any) { return nextProps.next; }
	render() {
		const { a, missing } = this.props;
		const { props } = this;
		return <div>{a}{missing}{this.props.s.t}{this.props.s.u}{this.props.o.any}{props.alias}</div>;
	}
}
export const D = createReactClass({ propTypes: { a: PropTypes.any }, render() { return <div>{this.props.a.b.c}{this.props.z}</div>; } });
type P = { a: string; n: { m: number } };
export const E = (props: P) => <div>{props.a}{props.n.m}{(props as any).q}{(props as any).n.k}</div>;
interface Base { a: string }
interface Derived extends Base { b: string }
export function F({ a, b, c }: Derived & { d: string }) { return <div>{a}{b}{c}</div>; }
export const G = React.memo((props: any) => <div>{props.g}</div>);
export const H = React.forwardRef<HTMLDivElement, { a: string }>((props: any, ref: any) => <div ref={ref}>{props.a}{props.b}</div>);
export const I: React.FC<{ a: string }> = (props) => <div>{(props as any).a}{(props as any).b}</div>;
// Not reported.
export function J(props: any) { return <div>{props.a}</div>; }
J.propTypes = { ...Other.propTypes };
export function K(props: Other.Props) { return <div>{props.a}</div>; }
export function l(props: any) { return props.a; }
export const M = ({ children }: { children: any }) => <div>{children}</div>;
