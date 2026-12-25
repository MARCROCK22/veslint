<script module lang="ts">
  let total = 0;
  while (true) {
    if (total > 1) break;
    total++;
  }
</script>
<script lang="ts">
  let count = $state(0); /* ñ 😀 */ for (;;) {
    if (!count) break;
    count++;
  }
</script>
<button onclick={() => { while (true) { if (count) break; count++; } }}>{count}{total}</button>
