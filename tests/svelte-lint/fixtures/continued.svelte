<script lang="ts" module>
	export let total = 1
</script>

<script lang="ts">
	(function log() { console.log(total); })()
	`text`
	type Totals = { all: number[] } // the totals
</script>

{#snippet sum(totals: Totals)}{totals.all.length + total}{/snippet}
{@render sum({ all: [total] })}
