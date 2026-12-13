declare const React: any, PropTypes: any;

export class A extends React.Component {
	static propTypes = { a: PropTypes.string.isRequired };
	static defaultProps = { a: '', b: 1 };
	render() { return <div />; }
}
