<script setup lang="ts">
const props = defineProps<{ value: boolean; text: string }>();
const text = String(props.text);
const flag: boolean = !!props.value;
function read(): boolean {
	return Boolean(text === 'é');
}
function inferred() { return Boolean(text === 'é'); }
</script>
<template>
	<p :title="String('x')" v-if="!!(text === 'x')">{{ +text.length }}{{ flag }}{{ read() }}{{ inferred() }}</p>
</template>
