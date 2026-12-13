declare const React: any;

export const A = ({ a }: any) => <div>{a}</div>;
export const B = (props: any) => { const { a } = props; return <div>{a}</div>; };
export const C = (props: any, { a }: any) => <div>{a}{props.b}</div>;
export class D extends React.Component {
	field = (() => { const { x } = this.props; return x; })();
	render() { const { a } = this.props, { b } = this.state, { c } = this.context; return <div>{a}{b}{c}{this.props.d}</div>; }
}
