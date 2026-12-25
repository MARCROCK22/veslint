<script lang="ts">
  // The parameters of a {#snippet} are of no function, the ones of the functions in it are.
  const inScript = (c: number = 1) => c;
  let count: number = 1;
</script>
{#snippet own(a: number = 1, b: string = '')}{a}{b}{/snippet}
{#snippet defaults(o = { m(x: number = 1) { return x; }, f: function (x: number = 1) { return x; }, a: (x: number = 1) => x })}{o.m()}{o.f()}{o.a()}{/snippet}
{#each [1] as item}{@const f = (x: string = '') => x}{f()}{inScript(item)}{count}{/each}
{@render own()}{@render defaults()}
