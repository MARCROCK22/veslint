<script lang="ts">
	const { name }: { name: string } = $props();
</script>

<p class="used">{name}</p>
<img src="a.png" />

<style lang="postcss">
	.used {
		color: red;
	}
	.unused {
		color: blue;
	}
</style>
