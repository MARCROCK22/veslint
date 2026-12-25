<script lang="ts">
  export let count = 0;
  $: if (count) { if (count > 1) count = 1; }
  $: { if (count) while (count) count--; }
</script>
<p>{count}</p>
