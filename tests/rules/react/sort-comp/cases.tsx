declare const React: any, createReactClass: any, rest: any;

// Reported.
export class A extends React.Component {
	render() { return <div />; }
	componentDidMount() {}
	static propTypes = {};
	onClick() {}
	constructor(props: any) { super(props); }
	get value() { return 1; }
	static create() {}
	'quoted'() {}
}
export const B = createReactClass({ render() { return <div />; }, ...rest, displayName: 'B', propTypes: {}, onClick() {} });
export class C extends React.Component {
	renderItem() {}
	handle = () => {};
	state = {};
	componentWillUnmount() {}
	render() { return <div />; }
}
// Not reported.
export class D extends React.Component {
	static displayName = 'D';
	constructor(props: any) { super(props); }
	componentDidMount() {}
	onClick() {}
	renderItem() {}
	render() { return <div />; }
}
export class E { render() {} constructor() {} }
