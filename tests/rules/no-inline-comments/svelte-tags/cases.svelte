<script lang="ts">
	let { name }: { name: string } = $props();
</script>

<button
	// lowercase in a tag
	//tight
	/*tight*/
	onclick={() => alert(name)} // after an attribute
	/* a  : comment's*/ title="a" /* second */ /* third */
>{name}</button>
<p>{/*tight too*/ name}{name /* fourth */}</p>
