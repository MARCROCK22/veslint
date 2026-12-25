<p>{first}</p>
{#each Object.keys(utility) as key}{key}{/each}
<p>
{first +
  second +
  second}
</p>
{utility.component}
<script lang="ts">
	import * as utility from "./util";

	let first = 1,
	    second = 2;
	$: {

	    first = second;

	}
</script>
