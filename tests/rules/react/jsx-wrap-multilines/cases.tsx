declare const App: any;
declare const foo: any;
export const a = <App>
  text
</App>;
export const b = (<App>
  text
</App>);
export const c = <App />;
let d;
d = <App>
  text
</App>;
export function E() {
  return <App>
    text
  </App>;
}
export const f = () => <App>
  text
</App>;
export const g = foo && <App>
  text
</App>;
export const h = foo ? <App>
  text
</App> : <b />;
