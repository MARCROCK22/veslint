<script lang="ts" module>
	export const total = 1;
</script>

<script lang="ts">
	(function log () {

	    console.log(total);

	}())`text`;
	interface Totals { all: number[] }
</script>

{#snippet sum(totals: Totals)}{totals.all.length + total}{/snippet}
{@render sum({all: [total]})}
