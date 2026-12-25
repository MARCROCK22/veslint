<script module lang="ts">
  const shared = [1, 2];
  export const inModule = shared[shared.length - 1];
</script>

<script lang="ts">
  let { items, text }: { items: number[]; text: string } = $props();
  const last = items.slice(-1)[0];
  const letter = text.charAt(text.length - 1);
</script>

<p title={String(shared[shared.length - 1])}>ñ 😀 {last}{letter}{items[items.length - 1]}{text.substring(0, 1)}</p>
{#if items[items.length - 1]}<input bind:value={items[items.length - 1]}>{/if}
<button onclick={() => items.slice(-1).pop()}>b</button>
