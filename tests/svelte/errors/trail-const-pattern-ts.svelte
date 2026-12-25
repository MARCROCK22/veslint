<script lang="ts">
	let a = 1;
</script>
{#if a}{@const { b } = a c}{b}{/if}
