<script lang="ts">
	// @ts-nocheck is after the first node of the document
	const { name }: { name: string } = $props();
	let isOpen = $state(false); // eslint-disable-line prefer-const
</script>

<button
	// TODO: a label
	// Tight
	/*
	 * Tight
	 */
	/* global tagged */
	// @ts-ignore
	/*
	 * A  : comment's
	 */

	onclick={() => {

	    alert(name);

	}}
	/* eslint-disable no-console */
	onfocus={() => {

	    console.log("a\u{A0}b");

	}}
	/* eslint-enable no-console */
	onblur={() => {

	    console.log(tagged);

	}}
	title={`a  


 	b	

`}
>{isOpen
    ? "shown"
    : "hidden"}</button>
<p>{/* Tight too*/ name}{name /* FIXME */}</p>
