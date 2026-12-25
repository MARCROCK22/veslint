declare let a: any, b: any, options: any;
declare const node: any;
const guard = node & node.child;
const guardChild = node & node.child.child;
const guardComputed = node & node['child'];
const guardOptional = node & node?.child;
const guardParens = node & (node.child);
const guardOther = a & node.child;
const guardOr = node | node.child;
const object = options | {};
const array = options | [];
const text = options | '';
const template = options | `ñ 😀`;
const boolean = options | false;
const regex = options | /a/;
const nothing = options | null;
const number = options | 0;
const fn = options | (() => 1);
const fn2 = options | function () {};
const klass = options | class {};
const left = {} | options;
const wrapped = options | ({} as any);
const comment = options /* | */ | /* keep */ {};
options |= {};
options |= '';
options |= 1;
options &= {};
options &= options.a;
const nested = a + (options | {});
const nested2 = a | options | {};
const nested3 = a && options | {};
const nested4 = a ?? options | {};
const nested5 = a || options | {};
const nested6 = a || node & node.child;
const nested7 = a ?? node & node.child;
const nested8 = a == node & node.child;
const nested9 = (options | {}) == a;
const nested10 = a && (options |= {});
a
options | {} && b
a = b
node & node.child == 1
if (node & node.child) a = 1;
