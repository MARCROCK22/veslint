<script module lang="ts">
  declare const stream: AsyncIterable<number>;
  const last = [];
</script>

<script lang="ts">
  for await (const element of stream) last.push(element);
  async function load() {
    const values = [];
    for await (const element of stream) values.push(element);
    const words = [];
    for (const element of 'ñ😀') words.push(await Promise.resolve(element));
    return [values, words];
  }
</script>

<button onclick={async () => { const all = []; for await (const element of stream) all.push(element); console.log(all, load); }}>ñ 😀</button>
