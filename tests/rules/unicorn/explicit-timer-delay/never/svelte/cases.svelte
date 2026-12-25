<script lang="ts">
  /* global setTimeout, window */
  const callback = () => {};
  setTimeout(callback, 0);
</script>
<button onclick={() => setTimeout(callback, 0)}>{window.setTimeout(callback, (0))}</button>
