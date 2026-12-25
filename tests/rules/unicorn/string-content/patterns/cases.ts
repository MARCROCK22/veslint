// The patterns in order, with a suggestion instead of a fix, a message of its own and one that only flags.
declare const name: string;
declare function gql(strings: TemplateStringsArray, ...values: unknown[]): string;
declare function tag(strings: TemplateStringsArray, ...values: unknown[]): string;
declare const styled: any;
export const a1 = 'no ... no';
export const a2 = "say -> it's";
export const a3 = 'a...b';
export const a4 = 'UNICORN and Unicorn';
export const a5 = 'forbidden word';
export const a6 = 'quote " here';
export const a7 = "quote ' here";
export const a8 = 'back\\slash ...';
export const a9 = '\uD83E no';
export const b1 = `no ${name} no`;
export const b2 = `\no \u0061 no`;
export const b3 = `path\\no ... ${name} -> \`x\``;
export const b4 = `${name}no${name}...${name}`;
export const b5 = `$no{ and dollar`;
export const b6 = `
	no
	...
`;
export const c1 = gql`no ${name}`;
export const c2 = tag`no ${name}`;
export const c3 = styled.div`no`;
export const c4 = styled(name)`no`;
export const c5 = styled.a.attrs({ no: 'no' })`no ${'no'} ${`no`}`;
export const c6 = styled['div']`no`;
export const d1 = { no: 'no', 'no key': 1 } as const;
export type E1 = 'no' | `no ${string}`;
export enum E2 { A = 'no', 'B no' = 'x' }
export const e3 = ('no' as string)!;
export const e4 = 'no' satisfies string;
import type {} from './no';
export const f1 = 'emoji 🦄 no';
export const f2 = 'é...ñ->';
export const f3 = 'aXbXc';
export const f4 = '';
export const f5 = ``;
export const f6 = 'tab	here';
export const f7 = 1 + 2;
export const f8 = /no/;
