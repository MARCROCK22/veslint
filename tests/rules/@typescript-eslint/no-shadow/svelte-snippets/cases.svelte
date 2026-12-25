<script lang="ts">
  function before() { let later = 1; let row = 2; let item = 3; return [later, row, item]; }
  function later() { return before; }
</script>
{#each [1] as i}{(() => { let row = i; return [row, later]; })()}{/each}
{#snippet row()}{@const a = () => { let row = 1; function item() {} return [row, item]; }}{a}{/snippet}
{#if true}
  {@const b = () => { let inner = 1; return inner; }}{b}
  {#snippet inner()}text{/snippet}
  {(() => { let inner = 2; return inner; })()}
{/if}
{#snippet item()}x{/snippet}
