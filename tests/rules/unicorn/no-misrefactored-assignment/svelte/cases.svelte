<script module lang="ts">
  let total = 0;
  total *= 2 * total;
</script>
<script lang="ts">
  let count = $state(0); /* ñ 😀 */ count += count + 1;
</script>
<button onclick={() => (count += (total ? 1 : 2) + count)}>{count}</button>
<button onclick={() => { count -= count - 1; }}>{(count += count + 1)}</button>
