// `unique` before another type than `symbol`, which TypeScript's checker reports.
let a: unique symbol;
let b: unique Foo;
let c: unique unique symbol;
let d = <unique Foo[]>e;
type F = keyof unique G | H;
