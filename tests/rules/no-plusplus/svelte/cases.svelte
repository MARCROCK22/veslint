<script lang="ts">
  let count = 0;
  count++;
  $: count--;
</script>
<button on:click={() => count++} on:focus={() => { for (let i = 0; i < 1; i++) {} }}>{count++}{--count}</button>
