<script lang="ts">
	class A { @dec x = 1; }
	let a = $state(new A());
</script>
<p>{a.x}</p>
