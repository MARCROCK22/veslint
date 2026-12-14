declare const React: any, x: any;

// Reported.
export function A(props: any) { return <div>{this.props.a}{props.b}</div>; }
export const B = (props: any) => { const { a } = this.props; return <div>{a}{props.b}</div>; };
export const C = React.memo(function C() { return <div>{this.state.a}</div>; });
export function D() { const f = () => this.props.a; return <div onClick={f} />; }
// Not reported.
export class E extends React.Component { render() { return <div>{this.props.a}</div>; } }
export function F() { return <div>{x.props.a}</div>; }
export function g() { return this.props.a; }
export const h = { I() { return <div>{this.props.a}</div>; } };
export class J { a: any; K() { return <div>{this.a}</div>; } }
