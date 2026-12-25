<script module lang="ts">
  const target = {a: 1};
  const first = new Proxy(target, {
    has() { return 1; },
    set() {},
  });
</script>

<script lang="ts">
  const second = new Proxy(target, {
    has: () => 'ñ😀',
    deleteProperty() {
      if (first) return true;
    },
    set() {
      process.exit(1);
    },
  });
</script>

<button onclick={() => { new Proxy(second, {has: () => 0}); }}>ñ</button>
<p title={new Proxy(second, {has() { return 0; }})}>{new Proxy(second, {has: () => null})}</p>
{#if new Proxy(second, {set() {}})}a{/if}
