declare const App: any;
export const a = <App  foo />;
export const b = <App foo   bar="a"  baz />;
export const c = (
  <App
    foo

    bar
    // why

    baz
  />
);
export const d = <App<string>  foo  {...{}} />;
export const e = <App foo /* a */  bar />;
