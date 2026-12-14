import React from 'react';
import PropTypes from 'prop-types';

export class A extends React.Component {
	static propTypes = { a: PropTypes.any, b: PropTypes.string, c: PropTypes.instanceOf(Map) };
	static contextTypes = { a: PropTypes.string };
	static childContextTypes = { a: PropTypes.string.isRequired };
	render() { return <div />; }
}
