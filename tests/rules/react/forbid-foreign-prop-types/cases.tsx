declare const Foo: any, propTypes: any, a: any;

// Reported.
export const x1 = Foo.propTypes;
export const x2 = Foo['propTypes'];
export const x3 = Foo?.propTypes.name;
export const { propTypes: x4 } = Foo;
export const { a: { propTypes: x5 } } = Foo;
Foo.propTypes.name = 1;
Foo(Foo.propTypes);
export function f({ propTypes: p }: any) { return p; }
// Not reported.
Foo.propTypes = {};
Foo['propTypes'] = {};
export const y1 = Foo[propTypes];
export const y2 = { propTypes: a };
export const { [propTypes]: y3, ...y4 } = Foo;
delete Foo.other;
