<script module lang="ts">
  const early = new AbortController();
  setTimeout(() => early.abort(), 1000);
  fetch('a', {signal: early.signal});
</script>
<script lang="ts">
  const controller = new AbortController();
  setTimeout(() => controller.abort(), 1000);
  fetch('a', {signal: controller.signal});
  const used = new AbortController();
  setTimeout(() => used.abort(), 1000);
</script>
<button onclick={() => { const inner = new AbortController(); setTimeout(() => inner.abort(), 10); fetch('a', {signal: inner.signal}); }}>a</button>
<button onclick={() => fetch('b', {signal: used.signal})}>a</button>
