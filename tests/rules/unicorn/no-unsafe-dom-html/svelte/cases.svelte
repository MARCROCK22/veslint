<script module lang="ts">
  /* global document, Document */
  document.body.innerHTML = 'a';
  document.write('a');
</script>
<script lang="ts">
  let element = document.body;
  let html = 'a';
  element.outerHTML = html;
  element.insertAdjacentHTML('beforeend', html);
  Document.parseHTMLUnsafe(html);
</script>
<button onclick={() => { element.innerHTML = html; }}>a</button>
<button onclick={() => element.insertAdjacentHTML('beforeend', html)}>a</button>
<button onclick={() => document.write(html)}>a</button>
{#if element}
  {(element.innerHTML = html)} {element.innerHTML} {@html html}
{/if}
<div bind:innerHTML={html}></div>
<div bind:innerHTML={element.innerHTML}></div>
<iframe srcdoc={html} title="a"></iframe>
