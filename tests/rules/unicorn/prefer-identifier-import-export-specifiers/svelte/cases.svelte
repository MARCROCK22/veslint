<script module lang="ts">
	import { 'a' as a } from './a';
	export { a as 'b' };
	export * as 'c' from './a';
</script>

<script lang="ts">
	import { 'd'as d } from './a' with { 'type': 'json' };
	export { d as 'e' };
</script>
