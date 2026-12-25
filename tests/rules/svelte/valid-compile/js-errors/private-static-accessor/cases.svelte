<script lang="ts">
	let a: any = $state(1);
	class A { static get #x() { return 1; } set #x(v) {} }
</script>

<p>{a}</p>
