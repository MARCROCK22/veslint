<script lang="ts">
	// @ts-nocheck is after the first node of the document
	const { name }: { name: string } = $props();
	let isOpen = $state(false); // eslint-disable-line prefer-const
</script>

<button
	// TODO: a label
	// tight
	/*
	 * tight
	 */
	/* global tagged */
	// @ts-ignore
	/*
	 * a  : comment's
	 */

	onclick={() => {

	    alert(name);

	}}

	onfocus={() => {

	    console.log("a\u{A0}b");

	}}

	onblur={() => {

	    console.log(tagged);

	}}
	title={`a  


 	b	

`}
>{isOpen
    ? "shown"
    : "hidden"}</button>
<p>{/* tight too*/ name}{name /* FIXME */}</p>
