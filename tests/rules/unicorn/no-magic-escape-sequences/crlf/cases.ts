// The columns after the line breaks of the file.
declare function log(...values: unknown[]): void;
declare const name: string;
log(`Before
\u00A0 ${name}
\u00A0\
\u00A0`);
const BREAKS = '\u00A0\
\u00A0';
log(BREAKS, 'a\
\u00A0');
