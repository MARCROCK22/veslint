declare const App: any;
export const a = <App foo />;
export const b = <App foo bar baz />;
export const c = <App
  foo bar={{
  }} baz
  {...{}} qux
/>;
