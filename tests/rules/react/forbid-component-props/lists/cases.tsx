declare const Foo: any, Bar: any, MyIcon: any, Svg: any;

export const list = [
	<Foo id="a" className="b" style={{}} data-x="1" onClick={Foo} />,
	<Bar id="a" className="b" style={{}} data-x="1" onClick={Foo} />,
	<MyIcon className="b" />,
	<Svg style={{}} className="b" />,
	<Foo.Bar onClick={Foo} className="x" />,
	<this.Foo className="x" style={{}} />,
	<div id="a" data-x="1" />,
];
