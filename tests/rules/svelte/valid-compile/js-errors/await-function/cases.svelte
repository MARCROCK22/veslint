<script lang="ts">
	let a: any = $state(1);
	function f() { await a; }
</script>

<p>{a}</p>
