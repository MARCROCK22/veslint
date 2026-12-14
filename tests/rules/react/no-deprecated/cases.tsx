import React, { createClass, PropTypes as Types, useState } from 'react';
import ReactDOM, { render, hydrate as hyd } from 'react-dom';
import { renderToNodeStream } from 'react-dom/server';

declare const require: any, x: any;

// Reported.
React.createClass({});
React.PropTypes.string;
React.DOM.div;
React.addons.TestUtils;
React.renderComponent();
ReactDOM.render(<div />, x);
ReactDOM.unmountComponentAtNode(x);
ReactDOM.findDOMNode(x);
export const { createClass: c2, Component } = React;
export const { PropTypes: p2 } = require('react');
export const { render: r2 } = require('react-dom');
export class A extends React.Component {
	componentWillMount() {}
	componentWillReceiveProps() {}
	componentWillUpdate() {}
	UNSAFE_componentWillMount() {}
	render() { return <div />; }
}
// Not reported.
React.createElement('div');
x.createClass({});
React['createClass']({});
export class B { componentWillMount() {} }
export { createClass, Types, useState, render, hyd, renderToNodeStream };
