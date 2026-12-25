let i = 0, k = 0;
declare const foo: any;
// Not reported: the afterthought of a loop.
for (; i < 1; i++) {}
for (; i < 1; (i++)) {}
for (; i < 1; i++, k--) {}
for (; i < 1; foo(), (i++, (k--, ++i))) {}
// Reported: inside another expression, or in another part of the loop.
for (; i < 1; foo(i++)) {}
for (; i < 1; k = i++) {}
for (; i < 1; i++ as any) {}
for (; i < 1; (i++, k++)!) {}
for (i++; i < 1; ) {}
for (; i++ < 1; ) {}
for (; i < 1; i++) k++;
for (; i < 1; () => i++) {}
for (const x of [i++]) {}
while (i++, k++) {}
i++;
i++, k++;
