declare const App: any;
declare const value: any;
export const a = <App b a />;
export const b = <App a B c />;
export const c = <App b {...value} a d c />;
export const d = <App b /* first */ a />;
export const e = (
  <App
    c="a"
    b // why
    // another
    a
  />
);
export const f = <App data-b data-a a:b a:a />;
export const g = <App b c a b />;
