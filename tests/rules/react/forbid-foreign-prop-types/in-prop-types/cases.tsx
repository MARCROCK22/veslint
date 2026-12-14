declare const Foo: any, React: any;

export class A extends React.Component {
	static propTypes = { a: Foo.propTypes.a };
	static other = { a: Foo.propTypes.a };
}
export const B: any = () => <div />;
B.propTypes = { a: Foo.propTypes.a };
B.other = { a: Foo.propTypes.a };
export const C = { propTypes: { b: Foo.propTypes.b } };
