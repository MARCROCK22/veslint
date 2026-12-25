<script module lang="ts">
  declare const other: string;
  export const known = other.match(/a/);
</script>

<script lang="ts">
  let { text }: { text: string } = $props();
  const found = $derived(text.match(/ñ 😀/));
  const all = $derived(text.match(/a/g));
</script>

<p title={text.match(/a/)?.[0]}>{found}{all}{'a'.match(/a/)}{"foo"["match"](/foo/)}</p>
{#if text.match(/a/)}{text.match(/b/)}{/if}
{#each text.match(/a/) ?? [] as letter (letter)}{letter.match(/a/)}{/each}
<button onclick={() => text.match(/a/)}>a</button>
