declare const React: any;

export function A(props: any) { const { a, ...rest } = props; return <div {...rest}>{a}</div>; }
export function B(props: any) { const { a } = props; return <div {...props}>{a}</div>; }
export const C = (props: { a: string }) => { const { a } = props; return <div>{a}</div>; };
export class D extends React.Component {
	field = this.props.x;
	render() { return <div>{this.props.a}</div>; }
}
