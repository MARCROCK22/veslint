// `const` as the name of a type and `this` on the left of an assignment, which only the checker reports.
let a: const;
function b(c: const): const {}
let d = <const>e, f = <(const)>e, g = e as const, h = e as (const), i = e as const[];
this = j;
function l(this: string) {}
