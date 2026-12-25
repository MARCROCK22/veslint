<script lang="ts">
	let a: any = $state(1);
	a = { set x(b: any, c: any) {} };
</script>

<p>{a}</p>
