<script lang="ts">
	let a: any = $state(1);
	try {} catch ({ b }) { var b = 1; }
</script>

<p>{a}</p>
