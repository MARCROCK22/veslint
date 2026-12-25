// The statements of a module with an `await` its parser reads as a name first and then again.
(await { a: 1 })[0];
b;
(await { a: 1 })[0];;
c(await [d]);
let e = await (f);
await
g();
export {};
