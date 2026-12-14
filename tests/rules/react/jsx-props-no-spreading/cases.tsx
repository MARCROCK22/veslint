declare const App: any;
declare const props: any;
export const a = <App {...props} />;
export const b = <div {...props} />;
export const c = <App.Item {...props} />;
export const d = <App {...{ a: 1, b: props }} />;
export const e = <App {...{ a: 1, ...props }} />;
