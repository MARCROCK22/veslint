declare const App: any;
declare const foo: string;
export const a = <App>{
  foo
}</App>;
export const b = <App foo={foo}>{foo &&
  foo
}</App>;
export const c = <App foo={ // why
  foo}/>;
