<script module lang="ts">
  const early = document.querySelectorAll('a')[0];
  const all = document.querySelectorAll('a');
  if (all) early.remove();
</script>
<script lang="ts">
  let element = document.body;
  const items = element.querySelectorAll('a');
  const one = element.querySelector('a');
  if (!items) element.remove();
  element.querySelectorAll('#a').forEach(item => item.remove());
  if (one === undefined) element.remove();
</script>
<button onclick={() => element.querySelectorAll('a')[0]}>a</button>
<button onclick={() => { if (items) element.remove(); }}>a</button>
<button onclick={() => items ? 1 : 2}>a</button>
<button onclick={() => { element.querySelectorAll('a').item(0).remove(); }}>a</button>
{#if items}a{/if}
{#if !items}a{:else if all}b{/if}
{#if element.querySelectorAll('a')}
  {@const found = element.querySelectorAll('a')[0]}
  {found} {items ? 1 : 2} {items === null}
{/if}
{#if items && one}a{/if}
{#if one === undefined}a{/if}
{#each element.querySelectorAll('#a') as item}{item}{/each}
