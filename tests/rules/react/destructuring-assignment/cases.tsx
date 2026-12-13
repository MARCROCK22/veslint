declare const React: any, styled: any;

// Reported.
export const A = (props: any) => <div className={props.a}>{props.b.c}{props['d']}</div>;
export const B = (props: any, context: any) => <div>{context.a}</div>;
export class C extends React.Component {
	field = this.props.x;
	m() { return this.context.a; }
	render() { return <div>{this.props.a}{this.state.b}{this.props.c.d}</div>; }
}
export const D = React.memo(function D(props: any) { return <div>{props.a}</div>; });
// Not reported.
export const E = ({ a }: any) => <div>{a}</div>;
export const F = (props: any) => { const { a } = props; return <div>{a}</div>; };
export class G extends React.Component {
	m() { this.props.a = 1; this.context = {}; }
	render() { const { a } = this.props; return <div {...this.props}>{a}</div>; }
}
export const h = (props: any) => props.a;
export const i = { props: 1, get() { return this.props; } };
export const J = styled.div`color: ${(props: any) => props.color};`;
