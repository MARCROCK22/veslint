<script module lang="ts">
  const list: number[] = [];
  list.push(1);
  list.push(2);
</script>
<script lang="ts">
  list.push(3);
  list.push(4);
</script>
<button onclick={() => { list.push(5); list.push(6); }}>a</button>
{list.push(7)}
{list.push(8)}
{#if list.length > 0}
  {list.push(9)}
  {list.push(10)}
{/if}
