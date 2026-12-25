// The strings too, with the names of HTML and a suggestion.
declare const name: string;
declare function tag(strings: TemplateStringsArray, ...values: unknown[]): string;
export const a1 = '&#160; &#XA0; &#xa0; &#160 &#39;';
export const a2 = "&#9;&#10;&#33;&#46;&#65;&#0;&#13;";
export const a3 = '&#128;&#129;&#150;&#x9F;&#xD800;&#x110000;&#99999999999999999999;';
export const a4 = 'é&#x2060;🦄&#x1D504;&#x1D538;&#x27E8;&#8942;';
export const a5 = '&#8783;&#824;&#x201C;&#xFB01;&#x3BB;';
export const b1 = `&#169;${name}&#x000000A0; &#${name};`;
export const b2 = tag`&#169;${'&#169;'}`;
export const b3 = `
  &#169;`;
export type C1 = '&#169;' | `&#169;` | `&#169;${string}`;
export enum C2 { A = '&#169;', '&#169;' = 1 }
export const c3 = { '&#169;': '&#169;', ['&#169;']: 1 };
export const c4 = ('&#169;' as string)!;
export const c5 = '&#;&#x;&&#169;;';
export const c6 = '\u0026#169; \&#169;';
import data from './&#169;' with { '&#169;': '&#169;' };
export { data };
