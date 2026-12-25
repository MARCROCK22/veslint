<script module lang="ts">
  const shared = ['a', 'b'];
  for (const [index, value] of shared.entries()) console.log(value);
</script>

<script lang="ts">
  const { items }: { items: string[] } = $props();
  for (const [index, value] of items.entries()) console.log(index, 'ñ😀');
</script>

{#each items.entries() as [index, value]}{value}{/each}
<button onclick={() => { for (const [index, value] of shared.entries()) console.log(value); }}>ñ 😀</button>
