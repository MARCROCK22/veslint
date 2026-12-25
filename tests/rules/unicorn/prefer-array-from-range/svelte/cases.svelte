<script module lang="ts">
  export const inModule = [...Array(3).keys()];
</script>

<script lang="ts">
  const { length }: { length: number } = $props();
  const range = Array.from(Array(length).keys());
</script>

<p title={String([...Array(length).keys()])}>ñ 😀 {range}{[...Array(3).keys()]}</p>
{#each [...Array(length).keys()] as index}{index}{/each}
{#each Array.from(Array(length).keys()) as index}{index}{/each}
