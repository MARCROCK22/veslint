<script module lang="ts">
  const shared = new Set();
  for (const ñ of ['é😀']) shared.add(ñ);
</script>

<script lang="ts">
  const { entries }: { entries: [string, number][] } = $props();
  const own = new Map<string, number>()
  for (const [key, value] of entries) {
    own.set(key, value)
  }
  const nested = new Set<number>();
  for (const item of [1, 2].filter((x) => !nested.has(x))) nested.add(item);
</script>

<p title={new URLSearchParams(Object.entries({ a: '1' })).toString()}>ñ {own.size}</p>
