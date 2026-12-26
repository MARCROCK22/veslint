<script lang="ts" module> export const shared = 2; // The module's</script>
<script lang="ts" generics="
  T // An item
  extends /* Any */ string =
      string
">
	// The component's
	let { items, value = $bindable("") }: {"items": T[];
value?: string } = $props(),
	    clicks = $state(shared),
	    last = 3; // The last</script>

<button
	// A line comment
	type="button"

	/*
	 * A block comment
	 */
	onclick={(e) => {

	    /*
	     * E.detail is a number And so is this
	     */
	    clicks++;
	    e.preventDefault();

	}}
>{clicks}</button>
<input bind:value={

	/**
	 * get
	 */
	() => value,
	// Set
	(v) => value = v
} />
{#each items as item}{item}{last}{/each}
