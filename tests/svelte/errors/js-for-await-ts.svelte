<script lang="ts">
	let a = 1;
</script>
<p>{() => { for await (const b of a); }}</p>
