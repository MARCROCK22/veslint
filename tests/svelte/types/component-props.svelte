<script lang="ts">
	import Foo from './Foo.svelte';
	import * as UI from './ui';
	let value = $state('');
	let items = [{ id: 1, name: 'a' }];
	let instance: Foo;
</script>

<Foo
	{items}
	{value}
	name="static"
	count={1}
	template={`a${value}`}
	mixed="a {value} b"
	bool
	empty=""
	class={{ a: true }}
	onclick={(event) => console.log(event)}
	render={function (item) { return item }}
	nested={{ handler: (x) => x }}
	{...items[0]}
	bind:value
	bind:this={instance}
	on:close={(e) => console.log(e.detail)}
	let:item
>
	{item}
	{#snippet row(a, { b, c = 1 }, [d], ...rest)}{a}{b}{c}{d}{rest}{/snippet}
	<p slot="footer" let:close>{close}</p>
	{#snippet header()}head{/snippet}
	text
</Foo>
<UI.Button onclick={(e) => e.preventDefault()} label="x">{#snippet icon(size: number)}{size}{/snippet}</UI.Button>
<Foo render={(x) => x} items={[(y) => y]} />
<Foo {...{ a: 1 }} render={(x) => x} onclick={async (e) => { await e; }} />
<Foo children={() => 1} render={(x) => x}>body</Foo>
<Foo render={(x) => x} class="a" style:color="red" --rail-color="black" data-x="1" />
