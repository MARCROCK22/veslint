<script lang="ts" module> export const shared = 2; // the module's</script>
<script lang="ts" generics="
  T // an item
  extends /* any */ string =
      string
">
	// the component's
	let { items, value = $bindable("") }: {"items": T[];
value?: string } = $props();
	let clicks = $state(shared);
	const last = 3; // the last</script>

<button
	// a line comment
	type="button"

	/*
	 * a block
	 * comment
	 */
	onclick={(e) => {

	    /*
	     * e.detail is a number
	     * and so is this
	     */
	    clicks++;
	    e.preventDefault();

	}}
>{clicks}</button>
<input bind:value={

	/** get */
	() => value,
	// set
	(v) => value = v
} />
{#each items as item}{item}{last}{/each}
