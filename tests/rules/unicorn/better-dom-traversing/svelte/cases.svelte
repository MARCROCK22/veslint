<script module lang="ts">
  const first = document.body.children[0];
  document.body.querySelector('a')!.querySelector('b');
  let shared = document.body;
</script>
<script lang="ts">
  let element = document.body;
  element.childNodes[0];
  element.parentElement!.parentElement;
  function far() {
    return element.querySelector('a')!.querySelector('b')!.parentElement?.parentElement;
  }
</script>
<button onclick={() => element.children[0].remove()}>a</button>
<button onclick={() => element.parentElement!.parentElement!.click()}>a</button>
<button onclick={() => shared.children[2]}>a</button>
{#if element.children[0]}
  {@const child = element.childNodes[0]}
  {child.textContent} {element.children[3]} {element.parentElement?.parentElement}
{/if}
{#each element.children[0].children as item}{item.children[0]}{/each}
