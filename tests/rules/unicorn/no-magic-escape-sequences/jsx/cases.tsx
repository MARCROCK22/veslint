// The numeric references of JSX, but those of its own delimiters.
declare namespace JSX { interface IntrinsicElements { p: any } }
export const a1 = <p title="&#160; &#34; &#39; &#60;" lang='&#34; &#39;'>&#160;&#60;&#62;&#123;&#x7D;&#38;é🦄&#xA0;</p>;
export const a2 = <p title={'\u00A0'} data-x={`\u00A0`}>{'\u00A0'}{"&#160;"}\u00A0 &nbsp;</p>;
export const a3 = <p title="a
  &#160;
">
  &#x1F984;&#x110000;&#99999999;&#0;&#x0000022;
</p>;
