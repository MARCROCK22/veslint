<script module lang="ts">
  // The last statement of a script has none after it.
  const last = new AbortController();
</script>
<script lang="ts">
  setTimeout(() => last.abort(), 1000);
  fetch('a', {signal: last.signal});
  const end = new AbortController();
</script>
{setTimeout(() => end.abort(), 1000)}
<button onclick={() => fetch('b', {signal: end.signal})}>a</button>
