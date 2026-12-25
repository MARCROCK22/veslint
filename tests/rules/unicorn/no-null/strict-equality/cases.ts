export {};
declare const foo: any;
if (foo === null) {}
if (null === foo) {}
if (foo !== null) {}
if ((null) !== foo) {}
if (foo === (null as any)) {}
if (null! === foo || foo == null) {}
foo(null);
foo === null ? null : foo;
document.createAttributeNS(null, 'a');
function shadowed(undefined: any) { return foo === null; }
