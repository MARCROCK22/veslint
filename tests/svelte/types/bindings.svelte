<script lang="ts">
	import Foo from './Foo.svelte';
	let value = $state('');
	let checked = $state(false);
	let el: HTMLElement | null = $state(null);
	let foo: Foo;
	let boundValue = 1;
	const obj = $state({ a: { b: '' } });
	let tag = 'div';
</script>

<input bind:value bind:checked />
<input bind:value={value} /><input bind:value={obj.a.b} />
<input bind:value={() => value, (v) => (value = v)} />
<input bind:value={() => obj.a.b, (v) => { obj.a.b = v; }} bind:checked={null, (c) => c} />
<div bind:this={el}></div>
<div bind:this={() => el, (e) => (el = e)}></div>
<circle bind:this={() => el, (e) => e}></circle>
<Foo bind:this={foo} bind:value />
<Foo bind:this={() => foo, (f) => (foo = f)} bind:value={() => value, (v) => (value = v)} />
<svelte:element this={tag} bind:this={() => el, (e) => (el = e)} bind:clientWidth={null, (w) => w} />
<svelte:window bind:scrollY={() => 1, (y) => y} bind:innerWidth={boundValue} />
<div bind:clientWidth={(value, boundValue)}></div>
