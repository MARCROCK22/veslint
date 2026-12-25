<template>
  <button @click="run().then(use)">{{ promise.then(use) }}</button>
</template>

<script lang="ts">
declare const promise: Promise<number>;
declare function use(value: unknown): void;
async function shared() {}
shared();
promise.then(use);
export default {
  methods: { run() { shared(); promise.then(use); } },
};
</script>

<script setup lang="ts">
async function run() {}
const arrow = async () => {};
run();
arrow();
  run() ** 2;
(async () => {})();
promise.catch(use);
const kept = promise.then(use);
void run();
await run();
</script>
