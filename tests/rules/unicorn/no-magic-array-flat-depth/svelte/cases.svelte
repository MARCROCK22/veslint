<script module lang="ts">
  const values = [[[1]], [[2]]];
  values.flat(2);
</script>

<script lang="ts">
  const names = [[['é']], [['😀']]];
  const flat = names.flat(/* ñ */ 2).flat();
  const flatter = names.flat(3);
</script>

<p title={names.flat(2)}>ñ {names.flat(2)}</p>
<button onclick={() => { values.flat(2); }}>😀</button>
{#if names.flat(2)}<i>{names.flat(2)}</i>{/if}
{#each names.flat(2) as item}{item}{/each}
