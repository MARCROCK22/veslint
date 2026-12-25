// unicorn/no-named-default (81.0.2): `export {x as default}` becomes `export default x`.
const foo = 1, bar = 2;
export { foo as default, /* keep */ bar };
