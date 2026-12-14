declare const App: any;
declare const value: string;
export const a = <div>text</div>;
export const b = <div>{'text'}{'ok'}{'a' + 'b'}</div>;
export const c = <App foo="bar" bar="foo" baz={'foo'} qux={`foo`}>{`text`}{`${value}`}</App>;
export const d = <div>ok</div>;
