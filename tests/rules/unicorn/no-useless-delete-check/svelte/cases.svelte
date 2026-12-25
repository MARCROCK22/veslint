<script module lang="ts">
  const shared = new Set<string>();
  if (shared.has('é😀')) shared.delete('é😀');
</script>

<script lang="ts">
  const own = new Map<string, number>();
  if (own.has('ñ')) { own.delete('ñ') }
  function remove(key: string) {
    if (shared.has(key)) {
      shared.delete(key);
      console.log(key);
    }
  }
</script>

<button onclick={() => { if (own.has('a')) own.delete('a'); }}>ñ {remove('a')}</button>
