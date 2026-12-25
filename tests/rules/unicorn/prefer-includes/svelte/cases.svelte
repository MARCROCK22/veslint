<script module lang="ts">
  export const known = ['a'].indexOf('b') !== -1;
</script>

<script lang="ts">
  const { array, value }: { array: string[]; value: string } = $props();
  const has = $derived(array.indexOf(value) !== -1);
  const some = array.some((x) => x === value);
</script>

{#if array.indexOf(value) === -1}ñ 😀 {has}{some}{/if}
<p title={String('text'.lastIndexOf('a') === -1)}>{array.some((x) => x === value)}</p>
<button onclick={() => array.indexOf(value) < 0}>b</button>
{#each array as item (item)}{array.indexOf(item) >= 0}{/each}
