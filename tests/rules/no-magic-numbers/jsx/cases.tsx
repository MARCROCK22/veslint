declare const Foo: any;
// Not reported: JSX values.
const a = <Foo max={10} />;
const b = <Foo>{20}</Foo>;
// Reported.
const c = <Foo max={10 + 1} />;
const d = <Foo>{[30]}</Foo>;

export const More = () => <div {...{ a: 1 }} tabIndex={-2} title={3 + 4 as any}>{5}{-6}{[7]}<p key={8n as any}>9</p></div>;
