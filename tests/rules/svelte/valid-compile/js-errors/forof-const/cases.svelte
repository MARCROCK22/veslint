<script lang="ts">
	let a: any = $state(1);
	for (const x of [a]) const y = x;
</script>

<p>{a}</p>
