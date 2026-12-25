<script module lang="ts">
  later; const later = 1;
  export const usesInstance = () => outer;
  const outer = 1;
</script>
<script lang="ts">
  let { size = count, other = size }: { size?: number; other?: number } = $props();
  let count = $state(1);
  const doubled = $derived(tripled * 2);
  const tripled = $derived(count * 3);
  $effect(() => { arrowLater(); });
  helper();
  function helper() { return size + other + doubled; }
  const arrowLater = () => {};
</script>
<p>{count}{(() => { inTemplate; const inTemplate = 1; })()}</p>
{#each [each1] as each1, index (each1)}
  {@const first = second}
  {@const second = index}
  <button onclick={() => { handler; const handler = 1; }}>{each1}{first}</button>
{/each}
{@render row(1)}
{#snippet row(a: number, b = a, c = d, d = 1)}{a}{b}{c}{d}{/snippet}
