declare const React: any, PureComponent: any, hoc: any;

// Reported.
export class A extends React.PureComponent { shouldComponentUpdate() { return true; } }
export class B extends PureComponent { shouldComponentUpdate = () => true; }
export const C = class extends React.PureComponent { shouldComponentUpdate() { return true; } };
export const { D } = class extends React.PureComponent { static shouldComponentUpdate() { return true; } };
hoc(class extends React.PureComponent { shouldComponentUpdate() { return true; } });
export default class extends PureComponent { shouldComponentUpdate() { return true; } }
// Not reported.
export class E extends React.Component { shouldComponentUpdate() { return true; } }
export class F extends React.PureComponent { 'shouldComponentUpdate'() { return true; } }
export class G extends React.PureComponent { render() { return <div />; } }
