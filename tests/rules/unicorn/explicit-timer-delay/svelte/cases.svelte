<script module lang="ts">
  /* global setTimeout, setInterval, window */
  export const a = setTimeout(() => {});
</script>
<script lang="ts">
  const callback = () => {};
  setTimeout(callback);
  window.setInterval(callback);
  setTimeout(callback, 0);
</script>
<button onclick={() => setTimeout(callback)}>{setTimeout(callback)}</button>
{#if callback}
  {@const id = window.setTimeout((callback))}
  {id}
{/if}
