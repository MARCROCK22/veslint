declare const App: any;
export const a = <App onChange={1} b="a" key="a" c />;
export const b = <div a="a" dangerouslySetInnerHTML={{ __html: '' }} ref={null} B="b" />;
export const c = <App a="a" dangerouslySetInnerHTML={{ __html: '' }} />;
export const d = (
  <App
    b={{
      c: 1,
    }}
    a="a"
    open
    onClick
    onBlur={1}
  />
);
