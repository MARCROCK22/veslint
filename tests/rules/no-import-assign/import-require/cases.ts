// `import x = require()` is no ImportDeclaration, the only node the rule listens to.
import path = require('node:path');
import { sep } from 'node:path';
// @ts-expect-error
path = null;
// @ts-expect-error
path.sep = '/';
// @ts-expect-error
delete path.sep;
// @ts-expect-error
sep = '/';
// @ts-ignore
const both = require('node:fs');
// @ts-ignore
import both = require('node:fs');
void both;
