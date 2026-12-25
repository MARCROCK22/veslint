<script lang="ts">
  // {#each}, {#snippet}… are no functions; the ones inside their heads, and the calls, are.
  function inScript(
    a: number) { return a; }
  let { items }: { items: string[] } = $props();
</script>
{#snippet own(
  a: string)}{a}{/snippet}
{#snippet defaults(o = { m(
  x = 1) { return x; } }, p = inScript(
  2))}{o.m()}{p}{/snippet}
{#each items as { length = inScript(
  3) }}{length}{((
  x: number) => x)(1)}{/each}
{@render own('')}{@render defaults()}
