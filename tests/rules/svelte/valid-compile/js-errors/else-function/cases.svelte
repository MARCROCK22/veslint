<script lang="ts">
	let a: any = $state(1);
	if (a) {} else function f() {}
</script>

<p>{a}</p>
