<script>
	let c = 1;
	export let a;
	$: b = a;
	export function f() {}
</script>
{b}{c}
