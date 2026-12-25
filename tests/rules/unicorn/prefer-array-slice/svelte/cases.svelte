<script module lang="ts">
  const shared = [1, 2];
  export const inModule = shared.splice(-1)[0];
</script>

<script lang="ts">
  const { items }: { items: number[] } = $props();
  const last = items.splice(-1).at(0);
</script>

<p title={String(shared.splice(-1)[0])}>ñ 😀 {last}{items.splice(-1).at(0)}</p>
<button onclick={() => items.splice(1)[0]}>b</button>
