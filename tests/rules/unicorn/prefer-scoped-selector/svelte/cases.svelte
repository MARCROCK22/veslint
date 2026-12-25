<script module lang="ts">
  const early = document.body.querySelector('a b');
  document.querySelector('a b');
</script>
<script lang="ts">
  let element = document.body;
  const items = element.querySelectorAll('a > b');
  element.querySelector('a, b c');
</script>
<button onclick={() => element.querySelector('a b')}>a</button>
<button onclick={() => { element.querySelector(':scope a b'); }}>a</button>
{#if element.querySelector('a b')}
  {@const found = element.querySelector('a b')}
  {found}
{/if}
{#each element.querySelectorAll("a b") as one}{one}{/each}
