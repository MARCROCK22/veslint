<script module lang="ts">
  export const outer = new Array(1, 2);
</script>
<script lang="ts">
  let inner = Array(...outer)
  Array(1, 2)
</script>
<button onclick={() => { inner = Array(1, 2); Array() }}>{Array(1, 2)}{inner}</button>
{#each Array(1, 2) as item}{item}{/each}
{#if new Array().length}<p title={String(Array(3, 4))}></p>{/if}
