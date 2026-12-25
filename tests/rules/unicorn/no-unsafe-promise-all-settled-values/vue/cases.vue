<script lang="ts">
export const first = await Promise.allSettled([Promise.resolve(1)]);
first.map((result: any) => result.value);
</script>
<script setup lang="ts">
const results = await Promise.allSettled([Promise.resolve('ñ')]);
const values = results.map(result => result.status === 'fulfilled' ? result.value : '😀');
const unsafe = results.map((result: any) => result.value);
function run() {
	Promise.allSettled([1]).then(results => results.map((result: any) => result.value));
}
</script>
<template>
  <p :title="results.map(result => result.value).join()">{{ results.map(({value}) => value) }}</p>
  <button @click="() => { run(); results.map(result => result.value); }">ñ</button>
</template>
