declare function dedent(strings: TemplateStringsArray | string, ...values: unknown[]): string;
declare function outdent(strings: TemplateStringsArray | string, ...values: unknown[]): string;
declare function stripIndent(text: string): string;
declare function run(...values: unknown[]): string;
declare const utils: { dedent: typeof dedent };
declare const styled: { div: typeof dedent };
declare const value: string;
export const first = dedent`
one
	two
three
`;
function run1(): string {
  return dedent`
one
  two

    three
     
  four
`;
}
class Second {
  method(): string {
    if (value) {
      return outdent(`
          one
            two
      `) + stripIndent(`
          one`) + stripIndent(`
          one  
          `);
    }
    return outdent`
one
${value}
  ${value} two ${value}
    ${dedent`
inner
   more
`}
\n escaped
      `;
  }
}
export const third = /* HTML */ `
<div>
   <p></p>
</div>
`;
export const fourth = /*html*/ `
<div>
</div>`;
export const fifth = /** indent */ `
a
`;
export const sixth = /* indent */ (`
a
`);
export const seventh = // indent
`
a
`;
export const eighth = /* indent */ // other
`
a
`;
export const ninth = utils.dedent`
a
`;
export const tenth = styled.div`
a
`;
export const eleventh = run(dedent, `
a
`);
export const twelfth = dedent(`
a
`, `
b
`, (`
c
` as string), [`
d
`]);
export const spaces = dedent`   
   
   a
	b
`;
export const blank = dedent`

`;
export const blank2 = dedent`
   
   `;
export const text = dedent`a
b
`;
export const text2 = dedent`${value}
b
`;
export const breaks = dedent`
a b
     c
 d
`;
	export const tabs = dedent`
a
	`;
   export const margin = dedent`
a
`;
export const unicode = dedent`
é 𝒳 ${value} 😀
  é${value}
`;
	export const last = dedent`
	a
	  b
	`; run(`
	c
	`);
export { run1, Second };
