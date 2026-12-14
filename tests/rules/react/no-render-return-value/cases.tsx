declare const ReactDOM: any, React: any, x: any;

// Reported.
export const a = ReactDOM.render(<div />, x);
export const b = { c: ReactDOM.render(<div />, x) };
export const d = () => ReactDOM.render(<div />, x);
export function e() { return ReactDOM.render(<div />, x); }
let f; f = ReactDOM.render(<div />, x);
// Not reported.
ReactDOM.render(<div />, x);
export const g = React.render(<div />, x);
export const h = x.ReactDOM.render();
export const i = (ReactDOM.render(<div />, x), f);
export const j = [ReactDOM.render(<div />, x)];
