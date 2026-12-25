<script module lang="ts">
  process.nextTick(() => {});
</script>
<script lang="ts">
  const callback = () => {};
  process.nextTick(callback);
  setImmediate(callback);
  setTimeout(callback, 0);
</script>
<button onclick={() => { process.nextTick(callback); setTimeout(callback, 0); }}>{setImmediate(callback)}</button>
{#if callback}
  {@const tick = process.nextTick}
  {tick(callback)}
{/if}
