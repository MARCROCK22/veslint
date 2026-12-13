declare const React: any, rest: any;

// Reported.
export class A extends React.Component { static defaultProps = { b: 1, a: 1, C: 1, 'a-b': 1 }; }
export const B: any = () => <div />;
B.defaultProps = { b: 1, ...rest, d: 1, c: 1 };
const shared = { b: 1, a: 1 };
B.defaultProps = shared;
export class C extends React.Component { static getDefaultProps = { b: 1, a: 1 }; }
// Not reported.
export class D extends React.Component { static defaultProps = { a: 1, b: 1, ...rest, a2: 1 }; static other = { b: 1, a: 1 }; getDefaultProps() { return { b: 1, a: 1 }; } }
