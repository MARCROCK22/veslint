<script lang="ts">
	// @ts-nocheck is after the first node of the document
	let { name }: { name: string } = $props();
	let open = $state(false); // eslint-disable-line prefer-const
</script>

<button
	// TODO: a label
	//tight
	/*tight*/
	/* global tagged */
	// @ts-ignore
	// tslint:disable
	/* a  : comment's*/
	// eslint-disable-next-line no-alert, no-restricted-globals
	onclick={() => alert(name)}
	/* eslint-disable no-console */
	onfocus={() => console.log('a b')}
	/* eslint-enable no-console */
	onblur={() => console.log(tagged)}
	title={`a  


 	b	

`}
>{open ? 'shown' : 'hidden'}</button>
<p>{/*tight too*/ name}{name /* FIXME */}</p>
