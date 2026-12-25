<script lang="ts">
	let a: any = $state(1);
	function f() { for await (const x of a) {} }
</script>

<p>{a}</p>
