declare const App: any;
export const a = <App open b="a" a="b" ref={null} key="a" />;
export const b = (
  <App
    b="a"
    a={{
      c: 1,
    }}
    open
  />
);
