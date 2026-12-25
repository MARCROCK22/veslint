<script module lang="ts">
	export { first } from './a';
	import './b';
	export * from './a';
	export { second, a as b } from './a';
</script>

<script lang="ts">
	import './b';
</script>
