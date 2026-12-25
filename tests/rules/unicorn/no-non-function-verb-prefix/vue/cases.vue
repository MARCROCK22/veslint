<script lang="ts">
const getModule = 1;
export default { name: 'some-name', props: ['getX'], data: () => ({ getX: 1 }) };
</script>

<script setup lang="ts">
import { ref } from 'vue';
const getName = 'a', getRef = ref(1), getFunction = () => 1;
const getTyped: () => string = () => 'name', getText: string = 'name';
const { setTitle }: { setTitle: boolean } = { setTitle: true };
const { title: setRenamed }: { title: boolean } = { title: true };
function run(getX: number, getY: () => void) {}
class A { getX = 1; }
</script>

<template>
	<p :title="getName" @click="run(1, getFunction)">{{ getName }}</p>
	<p v-for="(getItem, getIndex) in [1]" :key="getIndex" @click="(getEvent) => getEvent">{{ getItem }}</p>
	<p @click="() => { const getLocal = 1; return getLocal; }" :a="(getY: number) => 1" />
	<p #default="{ getSlot }">{{ getSlot }}</p>
</template>
