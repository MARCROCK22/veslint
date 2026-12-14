declare const App: any;
declare const foo: any;
export const a = (
  <App>
    text
  </App>
);
export const b = (<App />);
export const c = foo && (
  <App />
);
export const d = foo ? (<App />) : <App />;
export const e = <App foo={(<b />)} />;
export const f = () => (
  <App />
);
