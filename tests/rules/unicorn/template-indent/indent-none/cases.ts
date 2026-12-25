declare function dedent(strings: TemplateStringsArray | string, ...values: unknown[]): string;
declare function outdent(strings: TemplateStringsArray | string, ...values: unknown[]): string;
declare function stripIndent(text: string): string;
declare function run(...values: unknown[]): string;
declare const utils: { dedent: typeof dedent };
declare const styled: { div: typeof dedent };
declare const value: string;
export const first = dedent`
a
		b
				c
`;
export const second = dedent`
a
    b
    c
`;
export const third = dedent`
   a
      b
   c
`;
export const fourth = dedent`
 a
  b
 c
`;
export const fifth = dedent`
a
b
`;
   export const sixth = `
     x`;
