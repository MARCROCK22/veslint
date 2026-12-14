declare const App: any;
declare const foo: any;
export const a = (
  <App
    foo={
      1
        }
    bar={[
      1,
      ]}
  >
    {foo &&
      <App />}
    {foo &&
    <App />}
    {foo
      ? <App />
      : <App />}
  </App>
);
