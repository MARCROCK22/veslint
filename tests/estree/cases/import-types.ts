// The argument of an import type in parentheses, whose literal is the source too.
let plain: import(('foo')).Bar, twice: import((('foo'))), template: import((`foo`)), typed: typeof import(('foo')).bar<number>;
