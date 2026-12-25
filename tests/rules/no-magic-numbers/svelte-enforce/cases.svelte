<script module lang="ts">
  export let outer = 1;
</script>
<script lang="ts">
  let { size = 2 }: { size?: number } = $props();
  let count = $state(3);
  const list = [4];
  type T = 5;
  $effect(() => { count = 6; });
</script>
{#each { length: 7 } as _, i (i + 8)}
  {@const doubled = i * 9}
  {@const fixed = 10}
  <button tabindex={11} style:width={12} class:big={size > 13} onclick={() => (count += 14)}>{doubled}{fixed}{15}{-16}</button>
{/each}
{#if count > 17}<p>{list[0]}</p>{:else if count === 18}<p>18</p>{/if}
{#snippet row(a = 19)}{a}{/snippet}
{@render row(20)}
{#await Promise.resolve(21) then value}{value as T}{/await}
{#key 22}<input value={23} />{/key}
