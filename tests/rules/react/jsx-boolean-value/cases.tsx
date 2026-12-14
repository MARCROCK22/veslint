declare const App: any;
export const a = <App foo={true} bar={false} />;
export const b = <App foo />;
export const c = <App foo = {true} bar={'true'} a:b={true} />;
export const d = <App {...{ foo: true }} foo={/* why */ true} />;
