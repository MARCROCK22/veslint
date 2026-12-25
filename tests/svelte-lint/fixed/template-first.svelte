<p>{first}</p>
{#each Object.keys(util) as key}{key}{/each}
<p>
{first +
  second +
  second}
</p>
{util.component}
<script lang="ts">
	import * as util from "./util";

	let first = 1;
	const second = 2;
	$: {

	    first = second;

	}
</script>
