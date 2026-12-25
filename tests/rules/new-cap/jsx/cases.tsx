declare const foo: any;
const a = <Foo a={Bar()} b={foo.Baz()} c={new foo()}>{Component({})}{new foo.bar()}</Foo>;
