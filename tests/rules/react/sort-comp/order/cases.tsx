declare const React: any;

export class A extends React.Component {
	render() { return <div />; }
	renderB() {}
	handleClick() {}
	set b(v: any) {}
	get b() { return 1; }
	field = 1;
	arrow = () => {};
	static a = 1;
	static m() {}
	other() {}
	componentDidMount() {}
	constructor(props: any) { super(props); }
}
