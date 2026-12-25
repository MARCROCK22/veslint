<script module lang="ts">
	const Number: any = 1;
	Foo(); Number(1);
</script>

<script lang="ts">
	let foo: any = $state(new bar()), Component = Make();
	$effect(() => { Foo(); $Store(); $Store.Call(); new $store(); Array(1); });
</script>

<p title={String(1)} onclick={() => Foo(1)} {...Spread()}>{foo.Bar()}{new foo()}{Array(1)}{Number(1)}{Date.UTC(1)}{globalThis.Date.UTC(1)}</p>
{#each Array(3) as Item, Index (Key(Item))}{Item()}{@const Error = Foo()}{Error()}{/each}
{#await new promise() then Value}{Value()}{:catch Failure}{Failure()}{/await}
{#snippet Row(String: any)}{String(1)}{/snippet}
{@render Row(1)}
{@render foo.Row(1)}
{@html Html()}
{#if Foo()}a{/if}
<Component a={Foo()} let:Object>{Object(1)}</Component>
