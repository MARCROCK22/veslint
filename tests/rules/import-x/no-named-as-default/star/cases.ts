// import-x/no-named-as-default: the names an `export *` brings, and modules that tell nothing.
import foo from '../lib/star.mjs';
import bar from '../lib/star.mjs';
import type foo2 from '../lib/star.mjs';
import absent from '../lib/absent.mjs';
import broken from '../lib/broken.mjs';
console.log(foo, bar, absent, broken);
export type { foo2 };
