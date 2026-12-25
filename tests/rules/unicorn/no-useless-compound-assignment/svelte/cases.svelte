<script module lang="ts">
  let shared = 1;
  shared += 0;
</script>
<script lang="ts">
  let count = $state(0); /* ñ 😀 */ count += 0;
  if (shared) {
    count -= 0;
  }
  $: count *= 1;
</script>
<button onclick={() => (count += 0)}>{count}</button>
<button onclick={() => { count += 0; }}>{count += 0}</button>
{#if count}{@const next = (count /= 1)}{next}{/if}
