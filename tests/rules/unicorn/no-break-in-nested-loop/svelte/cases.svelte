<script module lang="ts">
  const list = [1, 2];
  for (const a of list) for (const b of list) { if (a === b) break; }
</script>
<script lang="ts">
  /* ñ 😀 */ for (const a of list) switch (a) { case 1: break; }
</script>
{#each list as item}
  <button onclick={() => { for (;;) for (;;) break; }}>{item}</button>
  <button onclick={() => { for (;;) break; }}>{item}</button>
{/each}
