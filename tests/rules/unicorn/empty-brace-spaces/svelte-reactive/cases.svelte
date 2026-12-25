<script lang="ts">
	export let value: object = { };
	$: { }
	$: if (value) { }
	$: other = { };
	$: ({ } = value);
</script>

<p on:click={() => { }}>{other}</p>
