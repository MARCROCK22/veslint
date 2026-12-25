<script module lang="ts">
  const total = [1];
  total.map(String);
</script>
<script lang="ts">
  let { list }: { list: number[] } = $props();
  const own = $state([1]); /* ñ 😀 */ own.map(String);
  list.filter(Boolean);
  $: total.slice(1);
</script>
<button onclick={() => { own.map(String); }}>{list.map(String)}</button>
<button onclick={() => own.map(String)}>{total.map(String)}</button>
{#each own.map(String) as item}{item}{/each}
