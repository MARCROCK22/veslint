<script lang="ts">
  let a = 1, b = 2;
  const c = (a = b);
  a = b = 3;
  let d;
  $: d = a = b;
</script>
<button on:click={() => (a = b = 1)}>{c}{d}{(a = b = 2)}</button>
{#each [1] as item}
  {@const x = (a = item)}
  {@const y = a = b = item}
  {x}{y}
{/each}
