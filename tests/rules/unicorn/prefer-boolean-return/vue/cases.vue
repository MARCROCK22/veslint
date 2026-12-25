<script lang="ts">
export function first(shared: number) { if (shared) return true; return false; }
</script>
<script setup lang="ts">
const props = defineProps<{ value: string }>();
function read() {
	if (props.value === 'é') { return false; } else { return true; }
}
</script>
<template>
	<button @click="() => { if (value) { return true; } return false; }">{{ read() }}</button>
</template>
