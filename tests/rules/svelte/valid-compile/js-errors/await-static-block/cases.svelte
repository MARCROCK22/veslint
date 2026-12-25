<script lang="ts">
	let a: any = $state(1);
	class A { static { await a; } }
</script>

<p>{a}</p>
