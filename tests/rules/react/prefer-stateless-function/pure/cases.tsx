declare const React: any;

export class A extends React.PureComponent { render() { return <div>{this.props.a}</div>; } }
export class B extends React.PureComponent { render() { return <div />; } }
export class C extends React.Component { render() { return <div />; } }
