<script module lang="ts">
  export function shared(array: number[]) {
    for (const x of array.map((value) => value + 1)) console.log(x);
  }
</script>

<script lang="ts">
  const { items }: { items: number[] } = $props();
  for (const x of items.filter(Boolean)) console.log(x);
</script>

{#each items.map((value) => value) as item (item)}ñ 😀 {item}{/each}
<button onclick={() => { for (const x of items.map((value) => value)) console.log(x); }}>b</button>
