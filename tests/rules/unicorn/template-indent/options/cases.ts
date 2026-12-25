declare function css(strings: TemplateStringsArray): string;
declare function dedent(strings: TemplateStringsArray): string;
declare function run(...values: unknown[]): string;
declare const utils: { dedent: typeof run; a: { b: typeof css } };
export const first = css`
a
`;
export const second = dedent`
a
`;
export const third = utils.a.b`
a
`;
export const fourth = run(1, `
a
  b
`);
export const fifth = utils.dedent(`
a
`) + utils?.dedent(`
a
`) + utils.dedent?.(`
a
`);
export const sixth = /* é ü */ `
a
` + /* i̇ */ `
a
` + /* İ */ `
a
` + /* i */ `
a
` + /* HTML */ `
a
`;
export class Seventh {
	x = css;
	y = this.x`
a
`;
}
