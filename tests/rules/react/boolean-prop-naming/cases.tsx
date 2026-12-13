declare const React: any, PropTypes: any;

// Nothing is reported without the option `rule`.
export class A extends React.Component {
	static propTypes = { something: PropTypes.bool };
	render() { return <div />; }
}
