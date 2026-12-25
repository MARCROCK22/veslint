<script lang="ts">
	let a: any = $state(1);
	function f() { yield a; }
</script>

<p>{a}</p>
