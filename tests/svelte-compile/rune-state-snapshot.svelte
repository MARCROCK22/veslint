<script>
	let x = $state({});
	let a = $state.snapshot(x);
	$state.snapshot(x, 1);
</script>
<p>x</p>
