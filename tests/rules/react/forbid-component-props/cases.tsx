declare const Foo: any, p: any, foo: any;

export const list = [
	// Reported.
	<Foo className="a" />,
	<Foo style={{}} id="x" className />,
	<Foo.Bar className="a" />,
	<this.Foo style={p} />,
	// Not reported.
	<div className="a" style={{}} />,
	<foo.Bar className="a" />,
	<Foo {...p} other="className" a:className="x" />,
	<Foo.bar ClassName="x" />,
];
