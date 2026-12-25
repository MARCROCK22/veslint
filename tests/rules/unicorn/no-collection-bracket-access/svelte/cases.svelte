<script module lang="ts">
  const shared = new Map<string, number>();
  shared['é😀'] = 1;
  delete shared['a'];
</script>

<script lang="ts">
  const seen = new Set<string>();
  const read = shared['a'], has = seen['b'];
  shared['b'] = 2
</script>

<p title={shared['a']}>ñ {seen['a']}</p>
<button onclick={() => { shared['a'] = 1; delete shared['b']; }}>😀</button>
{#if shared['a']}<i>{shared['b']}</i>{/if}
{shared['c'] = 1}
