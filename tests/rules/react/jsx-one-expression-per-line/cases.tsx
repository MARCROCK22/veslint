declare const App: any;
export const a = <div>text</div>;
export const b = <div><b>one</b> two {3}</div>;
export const c = (
  <div>
    <b /><i />
    text <App /> more
    {1} {2}
    <App.Item /> text
    <a:b />
  </div>
);
export const d = <div>
  text</div>;
export const e = <> {1}</>;
