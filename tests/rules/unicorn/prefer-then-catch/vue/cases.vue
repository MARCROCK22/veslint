<template>
  <p @click="promise.then(onDone, onError)">{{ promise.then(onDone, onError) }}</p>
</template>

<script lang="ts">
declare const promise: Promise<number>;
declare const thenable: PromiseLike<number>;
declare function onDone(value: unknown): void;
declare function onError(error: unknown): void;
promise.then(onDone, onError);
export default { name: 'cases' };
</script>

<script setup lang="ts">
promise.then(onDone, error => {
  onError(error);
});
  promise.then(onDone, onError,);
thenable.then(onDone, onError);
promise.then(null, onError);
</script>
