<script module lang="ts">
  export const shared = new Map([[1, 'a']]);
  for (const x of shared.entries()) console.log(x);
</script>

<script lang="ts">
  const { items }: { items: number[] } = $props();
  const all = [...items.values()];
</script>

{#each shared.entries() as item (item[0])}ñ 😀 {item}{/each}
<p>{[...items.values()].length}{[...[1].values()].length}</p>
<button onclick={() => { for (const x of all.values()) console.log(x); }}>b</button>
