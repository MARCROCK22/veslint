<script lang="ts">
  const list = [1];
  let count = $state(0);
  function run() { let a = 1; a++; return a; }
</script>
{#each list as item}
  <button onclick={() => { run(); run(); count = item; }}>{item}</button>
  {#if item}{@const a = 1}{@const b = 2}{@const c = 3}{a}{b}{c}{/if}
{/each}
{#snippet row(x: number)}
  {@const a = 1}
  {@const b = 2}
  {x}{a}{b}
{/snippet}
{@render row(1)}
