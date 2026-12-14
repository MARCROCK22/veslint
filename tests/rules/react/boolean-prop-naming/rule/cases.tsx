declare const React: any, PropTypes: any, createReactClass: any, custom: any;

// Reported.
export class A extends React.Component {
	static propTypes = { something: PropTypes.bool, isOk: PropTypes.bool, b: PropTypes.bool.isRequired, 'c-d': PropTypes.bool, s: PropTypes.shape({ nested: PropTypes.bool, isFine: PropTypes.bool }) };
	render() { return <div />; }
}
export function B(props: any) { return <div>{props.a}</div>; }
B.propTypes = { a: PropTypes.bool, custom };
export const C = createReactClass({ propTypes: { a: PropTypes.bool, b: React.PropTypes.bool }, render() { return <div />; } });
type P = { a: boolean; isB: boolean; c?: boolean; n: { d: boolean } };
export const D = (props: P) => <div>{props.a}</div>;
interface IP { a: boolean }
export function E({ a }: IP) { return <div>{a}</div>; }
export const F = ({ a }: { a: boolean; hasB: boolean } & P) => <div>{a}</div>;
// Not reported.
export const G = (props: { isA: boolean; b: string }) => <div>{props.b}</div>;
export function h(props: P) { return props.a; }
