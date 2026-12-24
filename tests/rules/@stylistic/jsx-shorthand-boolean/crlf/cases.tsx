declare const App: any;
export const a = <App a={true} b={false} c d={ true } e={/* c */ true} f="true" g={!0} h={true as boolean} />;
export const b = <App a = {true} xml:lang={true} {...{ x: true }} é={true} i={
  true
} j={(true)} k={null} l={1} m={'true'} n={/true/}>{true}<App a={true}></App></App>;
export const c = <App<true> a /* one */ = /* two */ {true} />;
