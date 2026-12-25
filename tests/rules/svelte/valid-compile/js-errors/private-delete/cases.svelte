<script lang="ts">
	let a: any = $state(1);
	class A { #x = 1; m() { delete this.#x; } }
</script>

<p>{a}</p>
