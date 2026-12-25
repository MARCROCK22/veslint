<script lang="ts">
export const first = new Promise<void>(resolve => {
	resolve();
	resolve();
});
</script>
<script setup lang="ts">
declare const a: boolean;
const second = new Promise<string>((resolve, reject) => {
	if (a) {
		resolve('ñ😀');
	}

	reject();
});
function run() {
	return new Promise<void>((resolve, reject) => {
		try {
			resolve();
			first.then();
		} catch {
			reject();
		}
	});
}
</script>
<template>
  <button @click="new Promise(resolve => { resolve(1); resolve(2); })">{{ second }}</button>
  <button @click="() => { run(); new Promise((resolve, reject) => { resolve(1); reject(2); }); }">ñ</button>
</template>
