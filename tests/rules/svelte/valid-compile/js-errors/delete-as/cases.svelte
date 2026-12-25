<script lang="ts">
	let a: any = $state(1);
	delete (a as any);
</script>

<p>{a}</p>
