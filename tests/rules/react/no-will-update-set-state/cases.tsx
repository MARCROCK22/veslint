declare const x: any;

export class A { setState: any; componentWillUpdate() { this.setState({}); x(() => this.setState({})); } UNSAFE_componentWillUpdate() { this.setState({}); } componentDidUpdate() { this.setState({}); } }
