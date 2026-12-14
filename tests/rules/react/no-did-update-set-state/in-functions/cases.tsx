declare const x: any;

export class A { setState: any; componentDidUpdate = () => { x(() => this.setState({})); }; }
