<script module lang="ts">
  const all: any = {};
  const { a: [first] } = all;
  export { first };
</script>

<script lang="ts">
  let { list, name, deep: { x: { y } } }: any = $props();
  const object: any = {};
  const { [name]: a } = object;
  const { [name]: b, ...rest } = object;
  ({ a: object.b } = object);
</script>

{#each list as { c: [d], e: { f: { g } }, [name]: k } (d)}
  {@const { h: [i] } = object}
  <button onclick={() => ({ a: object.b } = object)}>{d}{g}{i}{k}{y}</button>
{/each}
{#await list then { value: [v] }}{v}{/await}
{#snippet row({ m: { n: { o } } }: any)}{o}{/snippet}
{@render row(object)}{a}{b}{rest}
