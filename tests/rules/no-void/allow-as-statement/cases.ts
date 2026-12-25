declare const foo: any;
// Not reported: the whole statement.
void 0;
void foo();
(void foo());
if (foo) void foo;
for (;;) void foo;
// Reported: the ones inside something else.
void void foo();
void foo(), foo();
(void foo() as any);
(void foo())!;
foo && void foo();
const a = void 0;
const b = () => void foo();
for (void foo; ; void foo) {}
export { a, b };
