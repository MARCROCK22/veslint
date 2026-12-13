declare const React: any;

// `this.refs` is reported only with a version of React below 18.3.
export class A extends React.Component {
	render() { return <div ref="a">{this.refs.a}<b ref={'b'} /><b ref={`c`} /><b ref /><b ref={() => {}} /><b a:ref="x" REF="y" /><b ref="" /></div>; }
}
