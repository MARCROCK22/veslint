declare const App: any;
declare const foo: any;
export const a = (
  <App>
    <App />
      <App />
      {foo}
    text
      <>
      </>
        </App>
);
export const b = foo
    ? <App />
    : <App>
      </App>;
export const c = foo && (
    <App>
        <App>
            text
              more
        </App>
    </App>
);
export const d = [
    <App />,
  <App />,
];
export function E() {
    return <App>
        <App />
            </App>;
}
export function F() {
    return (
        <App foo={
        1
        } />
        );
}
