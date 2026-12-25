<script module lang="ts">
  export const first = "&#160;";
</script>
<script lang="ts">
  import Component from './Component.svelte';
  let { label }: { label: string } = $props();
</script>
<!-- The cases of the rule's tests. -->
<p title="{label}" style:color="&#169;">&NoBreak;</p><!-- &#160; -->
<p>&#169<!-- omitted -->0</p>
<p title="Copyright &#169;" data-space=&#160>A&#x2060;<!-- omitted -->B</p><textarea>&#169;</textarea>
<p title="A&#160{label ?? '&#169;'}&#x2060;B"></p>
<!-- Elements. -->
<Component title='&#169;' other={'&#169;'} --color="&#169;">&#169;{#snippet row()}&#160;{/snippet}</Component>
<svelte:element this="p" title="&#169;">&#169;</svelte:element>
<svelte:head><title>&#169;</title><meta name="a" content="&#169;" /></svelte:head>
<noscript title="&#169;">&#169;<b title="&#169;">&#160;</b></noscript>
<iFrame title="&#169;">&#169;</iFrame>
<noembed><i>&#169;</i></noembed><noframes>&#169;</noframes>
<svg><title>&#169;</title><text>&#169;</text></svg>
{#if label}&#169;{:else}<b>&#160;</b>{/if}
{#each [1, 2] as item}&#169;{item}&#160;{/each}
{#key label}&#169;{/key}
{#await Promise.resolve(1)}&#169;{:then}&#160;{:catch}&#8212;{/await}
<pre>
&#169;
</pre>
<textarea title="&#169;">
&#169; {label} &#160;</textarea>
<input value=&#169; class="a &#169; {label}" class:a={label === '&#169;'} data-a=&#169;x />
<select><option value="&#169;">&#169;</option></select>
<a href="?a=1&copy=2&#169;&copy2">&copy2 &notit; &#169;</a>
<!-- References. -->
<p title="&#0; &#169;">&#0; &#169;</p>
<p title="&#xD800; &#169;">&#xD800; &#169;</p>
<p title="&#x110000; &#169;">&#x110000; &#169;</p>
<p title="&#99999999999; &#169;">&#99999999999; &#169;</p>
<p title="&#13; &#169;">&#13; &#169;</p>
<p title="&#x81; &#169;">&#x81; &#169;</p>
<p title="&#x80;&#x9F;&#000169;&#x0000A9">&#x80;&#x9F;&#000169;&#x0000A9</p>
<p title="&#X20AC; &#169;">&#X20AC; &#169;</p>
<p title="&#; &#x; &#xG; &#a; &# &#169;&#160">&#; &#x; &#xG; &#a; &# &#169;&#160</p>
<p title="&amp;#169; &#38;#169; &lt &unknown; &#169;">&amp;#169; &#38;#169; &lt &unknown; &#169;</p>
<p>&#9;&#10;&#33;&#34;&#35;&#38;&#39;&#40;&#60;&#62;&#65;&#91;&#96;&#123;&#125;&#127;</p>
<p title="é😀&#169;é😀 &#x1D504; &#64256;
    &#x2009;">
  é😀&#169;é😀 &#x1D504; &#x27E8; &#x2329; &#64256;
  &#x2009;&#x200B;&#x2060;
</p>
<style>
  p::after { content: "&#169;"; }
</style>
