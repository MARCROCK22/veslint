declare const App: any;
declare const foo: string;
export const a = <App>{foo
}</App>;
export const b = <App>{
  foo}</App>;
export const c = <App>{
  foo
}</App>;
export const d = <App foo={
  foo /* why */ } bar={ foo // a
  }/>;
export const e = <App>{/* only */}</App>;
