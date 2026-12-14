declare const React: any, PropTypes: any;

export function A({ a }: { a?: string }) { return <div>{a}</div>; }
export class D extends React.Component {
	static propTypes = { b: PropTypes.string };
	render() { return <div />; }
}
