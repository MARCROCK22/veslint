<script module lang="ts">
  const items: number[] = [];
  declare const ready: boolean;
  items.push(...(ready ? [1] : []));
</script>
<script lang="ts">
  items.push(...(ready ? [2] : []));
  function add() {
    items.push(...(ready ? [3] : []));
  }
</script>
<button onclick={() => { items.push(...(ready ? [4] : [])); add(); }}>a</button>
{items.push(...(ready ? [5] : []))}
{#if ready}
  {items.push(...(ready ? [6] : []))}
{/if}
