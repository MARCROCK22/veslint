declare const React: any, createReactClass: any, x: any;

// Reported, with a fix where there is one.
export class A extends React.Component {
	componentDidMount = () => { x(); };
	shouldComponentUpdate = (nextProps: any, nextState: any) => nextProps !== nextState;
	componentDidUpdate = (prev: any) => {
		// a comment
		x(prev);
	};
	componentWillUnmount = async () => { await x; };
	getSnapshotBeforeUpdate = () => (x());
	render = () => <div />;
	static getDerivedStateFromProps = () => ({});
}
export const B = createReactClass({ componentDidMount: () => { x(); }, render: () => <div />, getInitialState: () => ({ a: 1 }) });
// Not reported.
export class C extends React.Component {
	componentDidMount() {}
	componentWillUnmount = function () {};
	handle = () => {};
	render() { return <div />; }
}
export class D { componentDidMount = () => {}; }
