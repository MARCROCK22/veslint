<script lang="ts">
const completed = true;
const isText = 'a';
export default { data: () => ({ open: true, isTitle: 'a' }), methods: { ready() { return true; }, isReady() { return 'a'; } } };
</script>

<script setup lang="ts">
import { ref, computed, shallowRef } from './vue';
const props = defineProps<{ open: boolean; isLabel: string }>();
const { open, isLabel } = props;
const visible = ref(false), isVisible = ref(false), isName = ref('a'), shallow = shallowRef(false);
const isOpen = computed(() => props.open), isTitle = computed(() => props.isLabel), title = computed(() => true);
const active = props.open, used = true, unused = true;
let isChanged = ref(false);
isChanged = ref(true);
function toggle(on: boolean) {
	used && toggle(!on);
}
function ready() {
	return used;
}
</script>

<template>
	<p :hidden="used" :class="{ active }" @click="toggle(true)">{{ completed }}{{ ready() }}</p>
	<p v-for="(checked, isIndex) in [true]" :key="isIndex" @click="(event: boolean) => toggle(event)">{{ checked }}</p>
	<p @click="() => { const local = true; const isLocal = 'a'; return local && isLocal; }" :a="(isX: string) => 1" />
	<p #default="{ shown }: { shown: boolean }">{{ shown }}</p>
	<p v-if="visible && isVisible && isName && shallow">{{ isText }}</p>
</template>
