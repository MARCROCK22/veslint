<script lang="ts">
	let a: any = $state(1);
	a = { get x(b: any) { return b; } };
</script>

<p>{a}</p>
