// Members of any expression as targets: PatternVisitor walks every child.
declare let a: any, b: any, c: any, f: any;
[(a + b).k] = c;
[f(a, b).k] = c;
[(-a)[b]] = c;
[(a ? b : c).k] = f;
[`t${a}`[b]] = c;
[{ k: a }.k] = c;
[new f(a).b] = c;
[(a, b).k] = c;
[(a.b!) as any, (<any>f(a)[b])] = c;
({ [a.b]: f(a).k, k: (b ?? c).k = a } = c);
export {};
