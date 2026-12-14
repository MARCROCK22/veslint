// import-x/no-self-package-import: a package does not import itself by its name.
import a from '@scope/self';
import b from '@scope/self/deep';
import c from '@scope/self-other';
import d from './deep';
import e = require('@scope/self');
export * from '@scope/self/other.js';
const f = require('@scope/self');
const g = import('@scope/self');
import type { H } from '@scope/self';
export { a, b, c, d, e, f, g };
export type { H };
