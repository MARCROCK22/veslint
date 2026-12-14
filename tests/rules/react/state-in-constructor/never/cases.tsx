declare const React: any;

export class A extends React.Component { constructor(props: any) { super(props); this.state = {}; const f = () => { this.state = { a: 1 }; }; f(); this.state.a = 1; } }
export class B extends React.Component { state = {}; m() { this.state = {}; } }
export class C { state: any; constructor() { this.state = {}; } }
