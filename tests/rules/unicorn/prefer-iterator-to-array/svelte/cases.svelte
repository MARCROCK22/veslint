<script module lang="ts">
  export const shared = [...Iterator.from(['é😀'])];
</script>

<script lang="ts">
  const { map }: { map: Map<string, number> } = $props();
  const own = $derived([...map.values()]);
</script>

<p title={[...map.keys()].join()}>ñ {[...Iterator.from(own)]}</p>
{#each [...map.keys()] as key}{key}{/each}
