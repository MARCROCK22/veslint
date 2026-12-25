declare function tag(strings: TemplateStringsArray, ...values: unknown[]): string;
declare function run(...values: unknown[]): string;
export const first = tag`
a
`;
export const second = `
a
${run(`
b
`)}
`;
export const third = run(`
a
`);
export const fourth = [`
a
`];
export const fifth = { a: `
a
` };
