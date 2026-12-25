<script lang="ts">
  // {#each}, {#snippet}… are no functions; the ones inside their heads are.
  function inScript() { return 1; }
  let { items, promise }: { items: string[]; promise: Promise<string> } = $props();
</script>
{#snippet own(a: string, b = 1)}{a}{b}{/snippet}
{#snippet methods(o = { m() { return 1; }, f: function() { return 1; }, g: async() => 1, get x() { return 1; } })}{o.m()}{o.f()}{o.g()}{o.x}{/snippet}
{#each items as item, index (((): string => { function key() { return item; } return key(); })())}{index}{/each}
{#await promise then value}{value}{(function() { return value; })()}{:catch error}{error}{inScript()}{/await}
{@render own('')}{@render methods()}
