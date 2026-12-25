declare function dedent(strings: TemplateStringsArray | string, ...values: unknown[]): string;
declare function outdent(strings: TemplateStringsArray | string, ...values: unknown[]): string;
declare function stripIndent(text: string): string;
declare function run(...values: unknown[]): string;
declare const utils: { dedent: typeof dedent };
declare const styled: { div: typeof dedent };
declare const value: string;
export const other = `
      a
      ${run(`
   b`)}
      c`;
 export const first = dedent`
a
  b
`;
