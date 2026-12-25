<script module lang="ts">
  const table = { a: 1, b: 2 };
  const { a: first } = table;
  const { b: second } = table;
  export const all = [first, second];
</script>

<script lang="ts">
  const source = String(1);
  const { length } = source;
  function read() {
    const inner = String(2);
    const { length } = inner;
    return length;
  }
  if (length > 1) {
    const { a } = table;
    const { b } = table;
    console.log(a, b);
  }
</script>

<button onclick={() => { const x = String(read()); const { length } = x; console.log(length); }}>{length}</button>
{#each all as item (item)}
  {@const text = String(item)}
  {@const { length } = text}
  {length}
{/each}
