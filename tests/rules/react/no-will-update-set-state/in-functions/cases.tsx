declare const x: any;

export class A { setState: any; UNSAFE_componentWillUpdate = () => { x(() => this.setState({})); }; }
