declare const React: any, PropTypes: any;

export class A extends React.Component {
	static propTypes = { a: PropTypes.bool, b: PropTypes.flag, c: PropTypes.string, d: PropTypes.shape({ e: PropTypes.bool }) };
	render() { return <div />; }
}
