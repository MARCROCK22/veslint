<script module lang="ts">
  export function shared(array?: number[]) {
    for (const x of array ?? []) console.log(x);
    if (array) {
      for (const x of array) console.log(x);
    }
  }
</script>

<script lang="ts">
  const { items }: { items?: number[] } = $props();
  for (const x of items ?? []) {
    console.log(x);
  }
  if (items) {
    for (const x of items) {
      console.log(x);
    }
  }
</script>

{#each items ?? [] as item (item)}ñ 😀 {item}{/each}
<button onclick={() => { for (const x of items ?? []) console.log(x); }}>b</button>
