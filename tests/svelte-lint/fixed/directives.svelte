<script lang="ts">
	// eslint-disable-next-line no-var
	var first = 1;
	/* eslint-disable eqeqeq */
	const isSame = first == 1;
	/* eslint-enable eqeqeq */
	const other = first == 2; // eslint-disable-line
	const third = 3;
</script>

<!-- eslint-disable-next-line -->
<p>{isSame} {other} {third == 3}</p>
