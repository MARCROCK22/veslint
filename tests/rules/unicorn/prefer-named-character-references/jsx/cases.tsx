// The names of HTML 4, in the text and the attributes.
declare namespace JSX { interface IntrinsicElements { p: any; Label: any } }
declare const label: string;
export const a1 = <p title="&#169; &#xA9;" lang='&#34;&#38;'>&#160;é&#xA0;🦄&#8212;{label}&#60;</p>;
export const a2 = <p>&#39;&#x27E8;&#x2060;&#9;&#XA0;&#160 &#xG0;&#000000160;&#00000160;&#x00000A0;&#x000000A0;</p>;
export const a3 = <p title="
  &#8364;&#128;
  &#x2329;">
  &#x232A;
  &amp;#160; &#38;#160;
</p>;
export const a4 = <p title={"&#160;"} data-x={`&#160;`}>{"&#160;"}{/* &#160; */}</p>;
export const a5 = <>&#198;&#230;&#978;&#0;&#x110000;&#99999999;</>;
