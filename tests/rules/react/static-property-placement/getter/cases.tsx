declare const React: any;

export class A extends React.Component {
	static propTypes = {};
	static displayName = 'A';
	static contextType = 1;
	static get defaultProps() { return {}; }
	render() { return <div />; }
}
A.childContextTypes = {};
A.displayName = 'B';
