import React from 'react';
import PropTypes, { any, object as obj, shape } from 'prop-types';

declare const createReactClass: any, rest: any;

// Reported.
export class A extends React.Component {
	static propTypes = { a: PropTypes.any, b: PropTypes.array.isRequired, c: PropTypes.object, d: React.PropTypes.any, e: any, f: obj, g: PropTypes.shape({ h: PropTypes.any }), i: PropTypes.arrayOf(PropTypes.object), j: PropTypes.oneOfType([PropTypes.array]), 'k-l': PropTypes.any, ...rest };
	static get other() { return 1; }
	render() { return <div />; }
}
export function B() { return <div />; }
B.propTypes = { a: PropTypes.any, b: shape({ c: PropTypes.object }) };
export const C = createReactClass({ propTypes: { a: PropTypes.array } });
const shared = { s: PropTypes.any };
export const D: any = () => <div />;
D.propTypes = shared;
// Not reported.
export class E extends React.Component {
	static propTypes = { a: PropTypes.string, b: PropTypes.arrayOf(PropTypes.string), c: (PropTypes as any)['any'] };
	static contextTypes = { a: PropTypes.any };
	static childContextTypes = { a: PropTypes.any };
	render() { return <div />; }
}
