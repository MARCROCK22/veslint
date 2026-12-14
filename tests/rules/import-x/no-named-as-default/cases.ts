// import-x/no-named-as-default: the name of an export for the default one.
import foo from './lib/esm.mjs';
import bar, { foo as other } from './lib/esm.mjs';
import main from './lib/esm.mjs';
import { default as foo2 } from './lib/esm.mjs';
export { default as foo } from './lib/esm.mjs';
export { default as main2, bar as foo3 } from './lib/esm.mjs';
export { default } from './lib/esm.mjs';
console.log(foo, bar, other, main, foo2);
