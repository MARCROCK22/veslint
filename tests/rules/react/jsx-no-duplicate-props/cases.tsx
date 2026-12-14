declare const App: any;
export const a = <App foo foo={1} Foo bar />;
export const b = <App foo {...{}} foo />;
export const c = <App a:b a:b />;
