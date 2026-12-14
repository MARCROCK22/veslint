// import-x/no-named-as-default: a module that exports both from another one, and one without a default.
import foo from '../lib/from.mjs';
export { default as foo } from '../lib/no-default.mjs';
console.log(foo);
