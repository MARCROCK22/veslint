<script lang="ts">
  let { a, b = $bindable() }: { a: Missing; b?: number } = $props();
  let count = $state(0);
  let double = $derived(count * missing);
  $effect(() => {
    missing2;
  });
  $inspect(count);
  $host();
  $missing;
  $state.raw(1);
  type A = typeof $state;
</script>
{#snippet row(item: MissingType)}{item}{missing}{/snippet}
{@render row(double)}{@render missingSnippet()}
<Missing {a} bind:b {@attach missing} onclick={() => missing} />
<svelte:window bind:innerWidth={missing} />
<style>p { color: red; }</style>
