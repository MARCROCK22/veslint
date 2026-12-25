<script lang="ts">
	import Foo from './Foo.svelte';
	let item = 1;
</script>

<Foo let:item let:other={o}>
	{item}{o}
	<div slot="named" let:item let:x={{ y }}>{item}{y}</div>
	<svelte:fragment slot="fragment" let:z>{z}{item}</svelte:fragment>
	<Foo slot="inner" let:item>{item}</Foo>
</Foo>
<div><Foo><p slot="a">{item}</p><p slot="b" let:q>{q}</p></Foo></div>
{item}
