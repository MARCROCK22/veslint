<script lang="ts">
  let { a, b, c }: { a: any; b: any; c: any } = $props();
  const d = (a, b);
</script>
{b, a}{(b, a)}{((b, a))}{ b, a }{(b), (a)}
<p title={b, a} class={(b, a)} onclick={() => (a, b)} onkeydown={() => ((a, b))}>{@html b, a}{@html (b, a)}</p>
{#if b, a}{a}{:else if (b, a)}{b}{/if}
{#if ((b, a))}{d}{/if}
{#key b, a}{a}{/key}
{#each (b, a) as item (b, item)}{item}{/each}
{#if d}{@const e = (b, a)}{e}{/if}
<!-- The expressions of a tag are in no parentheses of the file. -->
{!!a}{!a ? b : c}{a = b}{(a = b)}{a ** b}{"text"}{a ?? b}{a && b || c}{(a && b) || c}{a > 1 && 1 < a}{() => a}{async () => { await a; }}
<input bind:value={() => a, (v) => (a = v)} disabled={!!a} />
