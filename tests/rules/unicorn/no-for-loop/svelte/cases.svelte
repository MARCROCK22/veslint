<script module lang="ts">
  export function shared(array: number[]) {
    for (let i = 0; i < array.length; i++) {
      console.log(array[i]);
    }
  }
</script>

<script lang="ts">
  const { items }: { items: number[] } = $props();
  const own = $state([1]);
  for (let i = 0; i < items.length; i++) {
    const item = items[i];
    console.log(i, item);
  }
  for (let i = 0; i < own.length; i++) {
    console.log(own[i]);
  }
</script>

<p>ñ 😀</p>
<button onclick={() => { for (let i = 0; i < items.length; i++) { shared([items[i]]); } }}>b</button>
