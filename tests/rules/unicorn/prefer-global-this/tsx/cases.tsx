declare const anything: any;
const a = <window.Foo window={window} self={self.foo} />;
const b = <window.close>{window}{window.close()}</window.close>;
const c = <window />;
const d = <global.Foo.Bar />;
const e = <window:foo />;
const f = <p {...window} title={typeof window} />;
