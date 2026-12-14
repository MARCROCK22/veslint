declare const App: any;
export const a = <div>text</div>;
export const b = <div>{'text'}</div>;
export const c = <App foo="bar">{`text`}</App>;
export const d = (
  <>
    one
    <b>{'a' + 'b'}</b> two
  </>
);
export const e = <div> </div>;
export const f = 'a';
