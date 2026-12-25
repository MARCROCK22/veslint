<script lang="ts">
  const list = [1];
  for (const x of list) { continue; }
</script>
<button onclick={() => { for (const x of list) continue; }}>x</button>
