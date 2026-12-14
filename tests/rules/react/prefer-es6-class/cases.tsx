declare const React: any, createReactClass: any;

export const A = createReactClass({ render() { return <div />; } });
export const B = React.createClass({});
export const C = createReactClass(A);
export class D extends React.Component {}
export const E = { render() { return <div />; } };
