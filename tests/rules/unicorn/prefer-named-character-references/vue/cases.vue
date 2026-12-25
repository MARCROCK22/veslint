<script lang="ts">
export const label = "&#160;";
</script>
<template title="&#169;">
  <!-- The cases of the rule's tests. -->
  <p :title="'&#169;'">{{ "&#160;" }}</p>
  <style>.example::after {content: "&#169;"}</style>
  <p title="&copy;">&NoBreak; &#x1F929;</p><!-- &#160; -->
  <p title="Copyright &#169;" data-space=&#160>A&#x2060;B</p>
  <textarea>&#160</textarea><p title="&copyx &#128">&#169</p>
  <svg><script type="application/json" data-label="&#160;">{"label":"&#169;"}</script></svg>
  <!-- Elements. -->
  <Component title='&#169;' :other="'&#169;'" v-html="'&#169;'">&#169;<template #slot="{ a = '&#169;' }">&#160;</template></Component>
  <noscript title="&#169;">&#169;<b title="&#169;">&#160;</b></noscript>
  <iframe title="&#169;">&#160;</iframe><xmp>&#160;</xmp><noembed>&#160;</noembed><noframes>&#160;</noframes>
  <svg><title>&#169;</title><style data-a="&#169;">&#160;</style><text>&#169;</text><IFRAME>&#169;</IFRAME><foreignObject><p>&#169;</p></foreignObject></svg>
  <math><mi title="&#169;">&#8734;</mi></math>
  <pre>
&#169;
  </pre>
  <title>&#169;</title>
  <p v-pre title="&#169;">{{ '&#169;' }} &#160;</p>
  <p title title="" data-a=&#169; data-b=&#169;x>&#169;{{ '&#169;' }}&#160;{{ 1 }} &#169;</p>
  <!-- References. -->
  <p title="&#0; &#x0; &#xD800; &#x110000; &#99999999999; &#13; &#x81; &#x85; &#x80;">&#8364;</p>
  <p>&#0; &#169;</p>
  <p>&#xD800; &#169;</p>
  <p>&#x110000; &#169;</p>
  <p>&#99999999999999999999; &#169;</p>
  <p>&#13; &#169;</p>
  <p>&#x81; &#169;</p>
  <p>&#x80;&#x9F;&#X20AC;&#000169;&#x0000A9</p>
  <p>&#; &#x; &#xG; &#a; &# &#169;&#160</p>
  <p>&notit; &notin; &ampamp; &amp;#169; &#38;#169; &lt &unknown; &#169;</p>
  <p>&#9;&#10;&#33;&#34;&#35;&#38;&#39;&#40;&#60;&#62;&#65;&#91;&#96;&#123;&#125;&#127;</p>
  <p>é😀&#169;é😀 &#x1D504; &#x27E8; &#x2329; &#64256; &#x2009;&#x200B;&#x2060;</p>
  <p title="é😀&#169;é😀 &#x1D504; &#64256;
    &#x2009;">
    &#169;
    b &#160; &nbsp; c
  </p>
</template>
<style>
.a::after { content: "&#169;"; }
</style>
<docs title="&#169;">
&#169;
</docs>
