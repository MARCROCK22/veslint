<script module lang="ts">
  const early = document.body.innerText;
  const { innerText } = document.body;
</script>
<script lang="ts">
  let element = document.body;
  let store = { innerText: 'a' };
  element.innerText = early;
  const { innerText: text } = element;
  function read({ innerText: a }: HTMLElement) {
    return a + element?.innerText + store.innerText;
  }
</script>
<button onclick={() => element.innerText}>a</button>
<button onclick={() => { const { innerText } = element; read(innerText as never); }}>a</button>
<button onclick={() => store.innerText}>a</button>
{#if element.innerText}
  {@const value = element.innerText}
  {@const { innerText: other } = element}
  {value} {other} {element.innerText} {store.innerText}
{/if}
{#each [element] as { innerText: item }}{item}{/each}
