<script lang="ts">
	interface Row {
		id: number;
	}
	type Rows = Row[];
	enum Kind { A, B }
	let rows: Rows = $state([]), kind: Kind = Kind.A, rows: string = '';
</script>

<p>{rows}{kind}</p>
