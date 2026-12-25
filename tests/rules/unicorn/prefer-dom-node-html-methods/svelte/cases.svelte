<script module lang="ts">
  const early = document.body.innerHTML;
  document.body.innerHTML = early;
</script>
<script lang="ts">
  let element = document.body;
  const html = element.innerHTML;
  element.innerHTML = html;
  function read() {
    return element.innerHTML + element?.innerHTML;
  }
</script>
<button onclick={() => element.innerHTML}>a</button>
<button onclick={() => { element.innerHTML = 'a'; }}>a</button>
<button onclick={() => { read(element.innerHTML); }}>a</button>
{#if element.innerHTML}
  {@const value = element.innerHTML}
  {value} {element.innerHTML} {@html element.innerHTML}
{/if}
<div bind:innerHTML={element.innerHTML}></div>
