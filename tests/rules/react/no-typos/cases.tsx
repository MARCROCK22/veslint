import React from 'react';
import PropTypes, { string as str } from 'prop-types';

// Reported.
export class A extends React.Component {
	static PropTypes = {};
	static proptypes = {};
	static defaultprops = {};
	static ContextTypes = {};
	static childcontexttypes = {};
	static propTypes = { a: PropTypes.String, b: PropTypes.string.isrequired, c: PropTypes.shape({ d: PropTypes.Bool }), e: PropTypes.arrayOf(PropTypes.Number), f: PropTypes.oneOfType([PropTypes.Func.isRequired]) };
	getderivedstatefromprops() {}
	ComponentDidMount() {}
	shouldComponentupdate() {}
	componentwillunmount = () => {};
	Render() {}
}
(A as any).PropTypes = {};
A.PropTypes = {};
export function B() { return <div />; }
B.PropTypes = {};
B.defaultProps = {};
// Not reported.
export class C extends React.Component {
	static propTypes = { a: PropTypes.string.isRequired, b: str, c: (PropTypes as any)['Foo'], d: React.PropTypes.string };
	static getDerivedStateFromProps() {}
	componentDidMount() {}
	render() { return <div />; }
}
export class D { static PropTypes = {}; ComponentDidMount() {} }
export const E = { PropTypes: {} };
