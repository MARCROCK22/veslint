<script module lang="ts">
  export const shared = new Set([...['é😀'], ...['ñ']]);
</script>

<script lang="ts">
  const { first, second, text }: { first: number[]; second: Iterable<number>; text: string } = $props();
  const own = $derived(new Set([...first, ...second]));
  const letters = $derived(new Set([...first, ...text]));
</script>

<p title={String(new Set([...first, ...first]).size)}>ñ {Array.from([...first, ...second])}</p>
{#each Array.from([...first, ...second]) as x}{x}{/each}
{#each [...first, ...second] as x}{x}{/each}
