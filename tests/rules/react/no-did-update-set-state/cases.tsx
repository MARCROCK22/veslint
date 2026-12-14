declare const x: any;

export class A { setState: any; componentDidUpdate() { this.setState({}); x(() => this.setState({})); } componentDidMount() { this.setState({}); } }
export const B = { componentDidUpdate() { this.setState({}); } };
