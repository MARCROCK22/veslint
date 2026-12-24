<script lang="ts">
  let { d = 1, c = d, b, a }: { a: number; b: number; c?: number; d?: number } = $props();
  const options = { f: 1, e: 2 };
</script>

<p style={{ h: 1, g: 2 }} {...{ j: 1, i: 2 }}>{JSON.stringify({ l: options, k: a + b + c })}</p>
{#each [{ y: 1, x: 2 }] as { y, x }}{x}{y}{/each}
{#snippet row({ n, m }: { n: 1; m: 2 })}<b>{n}{m}</b>{/snippet}
{@render row({ n: 1, m: 2 })}
