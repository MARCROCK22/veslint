declare const App: any;
export const a = <App><b>a</b></App>;
export const b = <App><b><i>a</i></b></App>;
export const c = <App><><i><u /></i></></App>;
const inner = <b><i /></b>;
export const d = <App>{inner}</App>;
export const e = <App>{[1].map(() => <b />)}</App>;
