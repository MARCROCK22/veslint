<script module lang="ts">
  declare const firstSignal: AbortSignal;
  declare const secondSignal: AbortSignal;
  const early = new AbortController();
  firstSignal.addEventListener('abort', () => early.abort());
  secondSignal.addEventListener('abort', () => early.abort());
  fetch('a', {signal: early.signal});
</script>
<script lang="ts">
  const signals = [firstSignal, secondSignal];
  const controller = new AbortController();
  for (const signal of signals) signal.addEventListener('abort', () => controller.abort());
  fetch('a', {signal: controller.signal});
  const used = new AbortController();
  for (const signal of signals) signal.addEventListener('abort', () => used.abort());
</script>
<button onclick={() => { const inner = new AbortController(); firstSignal.addEventListener('abort', () => inner.abort()); secondSignal.addEventListener('abort', () => inner.abort()); fetch('a', {signal: inner.signal}); }}>a</button>
<button onclick={() => fetch('b', {signal: used.signal})}>a</button>
