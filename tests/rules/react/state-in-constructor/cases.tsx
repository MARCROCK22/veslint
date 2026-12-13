declare const React: any;

export class A extends React.Component { state = {}; static other = 1; }
export class B extends React.Component { static state = {}; 'state' = {}; }
export class C extends React.PureComponent { state: any; constructor(props: any) { super(props); this.state = {}; } }
export class D { state = {}; }
