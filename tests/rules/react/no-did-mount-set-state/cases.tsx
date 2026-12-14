declare const React: any, x: any;

export class A extends React.Component {
	componentDidMount() {
		this.setState({});
		if (x) this.setState?.({});
		x(() => { this.setState({}); });
		x.setState({});
	}
	componentDidUpdate() { this.setState({}); }
}
export class B { componentDidMount = () => { (this as any).setState({}); this.setState(); }; setState: any; }
export const C = { componentDidMount: function () { this.setState({}); } };
