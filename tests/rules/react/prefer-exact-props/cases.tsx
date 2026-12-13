declare const React: any, PropTypes: any;

// Nothing is reported without the setting propWrapperFunctions, but for types of Flow.
export class A extends React.Component {
	static propTypes = { a: PropTypes.string };
	render() { return <div>{this.props.a}</div>; }
}
export function B(props: { a: string }) { return <div>{props.a}</div>; }
(B as any).propTypes = { a: PropTypes.string };
