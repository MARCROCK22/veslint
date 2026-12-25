<p onclick={() => { count += 1; }}>{count}</p><p onclick={() => { count += 1; }}>{count}</p>
<!-- svelte-ignore a11y_click_events_have_key_events -->
<p onclick={() => { count += 1; }}>{count}</p>
<script lang="ts">
	let count: number = $state(0);
</script>
