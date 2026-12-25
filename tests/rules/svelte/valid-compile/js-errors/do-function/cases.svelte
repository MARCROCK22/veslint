<script lang="ts">
	let a: any = $state(1);
	do function f() {} while (a);
</script>

<p>{a}</p>
