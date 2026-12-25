<script lang="ts">
  let { items }: { items: number[] } = $props();
  if (items.length > 0) {
    for (const item of items) console.log(item);
  }
  const all = items.length === 0 || items.every(Boolean);
</script>

<!-- ñ 😀: the loop keeps the indentation of the file's line -->
{all}{items.length > 0 && items.some(Boolean)}
<button
  onclick={() => {
    if (items.length > 0) {
      for (const item of items) {
        console.log(item);
      }
    }
  }}>a</button>
<button onclick={() => { if (items.length > 0) { for (const item of items) {
  console.log(item);
} } }}>b</button>
<button onclick={() => {
  let n = 1
  if (items.length > 0) { for (const item of items) {
    n += item;
  } }
}}>c</button>
