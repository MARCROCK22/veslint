<script lang="ts">
	let a: any = $state(1);
	a = $state(2);
	$: a;
	let a: any = 3;
</script>

<p>{a}</p>
{@const b = 1}
