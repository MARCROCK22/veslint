<script lang="ts">
	let a: any = $state(1);
	namespace A { const b: number = 1; export = b; }
</script>

<p>{a}</p>
