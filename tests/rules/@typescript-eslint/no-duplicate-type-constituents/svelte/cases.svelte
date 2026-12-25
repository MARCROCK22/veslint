<script lang="ts">
  // The parameters of a {#snippet} are of no function: an explicit undefined is not reported in them.
  const inScript = (c?: string | undefined) => c;
  let { items }: { items: (string | string)[] } = $props();
</script>
{#snippet own(a?: string | undefined, b?: string | string, c?: undefined | string | undefined)}{a}{b}{c}{/snippet}
{#snippet nested(f: (x?: number | undefined) => void, g: { m(x?: number | undefined): void; (x?: number | undefined): void })}
  {f(1)}{g.m(1)}{((x?: number | undefined) => x)(1)}
{/snippet}
{#snippet defaults(o = { m(x?: number | undefined) { return x; }, f: function (x?: number | undefined) { return x; } })}{o.m(1)}{o.f(1)}{/snippet}
{#each items as item}{@const f = (x?: string | undefined) => x}{f(item)}{inScript(item)}{/each}
{@render own()}{@render nested(() => {}, null as never)}{@render defaults()}
