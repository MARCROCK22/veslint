<script lang="ts">
	import Foo from './Foo.svelte';
	const attachment = (node: Element) => () => node;
</script>

<div {@attach attachment} {@attach (node) => { node.id; }}></div>
<Foo {@attach attachment} />
