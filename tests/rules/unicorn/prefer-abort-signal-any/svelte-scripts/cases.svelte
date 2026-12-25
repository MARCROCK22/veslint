<script module lang="ts">
  // The last statement of a script has none after it.
  declare const firstSignal: AbortSignal;
  declare const secondSignal: AbortSignal;
  const last = new AbortController();
</script>
<script lang="ts">
  firstSignal.addEventListener('abort', () => last.abort());
  secondSignal.addEventListener('abort', () => last.abort());
  fetch('a', {signal: last.signal});
  const end = new AbortController();
</script>
{firstSignal.addEventListener('abort', () => end.abort())}
{secondSignal.addEventListener('abort', () => end.abort())}
<button onclick={() => fetch('b', {signal: end.signal})}>a</button>
