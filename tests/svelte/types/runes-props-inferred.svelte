<script lang="ts">
	let { a, b = 1, 'c-d': c = 'x', e = [], f = null, g = $bindable(2), h = $bindable() , ...rest } = $props();
	export function reset() { a = 1 }
	export { b as bb };
</script>

{a}{b}{c}{e}{f}{g}{h}{rest.i}
