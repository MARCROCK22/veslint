<script module lang="ts">
  export function outer() {}
</script>
<script lang="ts">
  let { onclick = () => {} }: { onclick?: () => void } = $props();
  const list = [1];
  $effect(() => {});
  $effect(() => { /* waiting */ });
  class Inner { method() {} }
  void Inner;
</script>
{#each list as item (item)}
  <button {onclick} onkeydown={() => {}} onkeyup={function named() {}} onfocus={async () => { }}>{item}</button>
{/each}
{#snippet row(a: number)}{a}{(() => {})()}{/snippet}
{#if list.length}<p>{@render row(1)}</p>{/if}
{#await Promise.resolve(() => {}) then value}{value}{/await}
{#if list}{@const later = () => {}}{later}{/if}
