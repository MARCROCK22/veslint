<script lang="ts">
	const b: number = 1;
</script>

<p class="used">{b}</p>

<style lang="postcss">
	.used {
		$color: red;
		color: $color;
	}
	@apply .a, }
</style>
