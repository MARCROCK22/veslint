<script module lang="ts">
  const shared = { name() { return 'ñ'; }, get value() { return 1; } };
</script>

<script lang="ts">
  const object = { a() { return 1; }, async b(x: number): Promise<string> { return `😀${x}`; }, c() { return this; } };
</script>

<p title={{ a() { return 1; } }.a() + shared.name()}>ñ {{ a() { return (1, 2); } }.a()}</p>
<button onclick={() => object.b({ a() { return 1; } }.a())}>😀</button>
{#if { a() { return 1; } }.a()}<i>{JSON.stringify({ a() { return { b: 1 }; } })}</i>{/if}
