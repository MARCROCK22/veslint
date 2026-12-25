<script lang="ts">
  const o = {};
  for (const x in o) { x; }
</script>
<button onclick={() => { for (const x in o) { if (x) continue; x; } for (const x in o) x; }}>x</button>
