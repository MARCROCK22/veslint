<script lang="ts">
export const known = ['a'].indexOf('b') !== -1;
</script>
<script setup lang="ts">
const { array, value, flag } = defineProps<{ array: string[]; value: string; flag: boolean }>();
const pattern = /a/;
const text = 'text';
const start = 0;
function read(...all: unknown[]) {
  return String(all);
}
const has = array.indexOf(value) !== -1 || text.lastIndexOf('a') === -1;
const some = array.some((x) => x === value);
console.log([1].indexOf(1) != -1);
</script>
<template>
  <p v-if="array.indexOf(value) !== -1" v-show="text.lastIndexOf('a') === -1">ñ 😀 {{ has }}{{ some }}</p>
  <p v-else-if="flag && array.indexOf(value) < 0" :title="String(array.indexOf(value) > -1)">{{ array.indexOf(value) === -1 }}</p>
  <button @click="return(array.indexOf(read(/* keep */))) !== -1"></button>
  <button @click="throw(array.indexOf(read(/* keep */))) !== -1"></button>
  <button @click="() => { read(array.some((x) => x === value)); }">{{ array.some((x) => x === value) }}</button>
  <button @click="read()
(array.indexOf(value) === -1).valueOf()"></button>
  <i v-for="item of (array.indexOf(value) !== -1 ? array : [])" :key="item">{{ item }}{{ array.indexOf(item) !== -1 }}</i>
  <div v-if="array.indexOf((/* keep */ value)) > -1"></div>
  <div v-if="array.slice(/* keep */).lastIndexOf(value) === -1"></div>
  <div v-if="array.indexOf((read(), value)) !== -1"></div>
  <div v-if="text.lastIndexOf(/a/) === -1"></div>
  <div v-if="[pattern].indexOf(/a/) !== -1"></div>
  <div v-if="'foobar'.indexOf('foo') !== -1"></div>
  <div v-if="text.indexOf('foo') != -1"></div>
  <div v-if="text.indexOf('foo') <= -1"></div>
  <div v-if="text.indexOf('foo') == -1"></div>
  <div v-if="'foobar'.indexOf('foo') >= 0"></div>
  <div v-if="[1,2,3].indexOf(4) !== -1"></div>
  <div v-if="''.indexOf('foo') < 0"></div>
  <div v-if="(array || text).indexOf('foo') === -1"></div>
  <div v-if="array /* keep */ .indexOf(value) > -1"></div>
  <div v-if="array /* keep */ .lastIndexOf(value) === -1"></div>
  <div v-if="array.indexOf(/* keep */ value) > -1"></div>
  <div v-if="array.indexOf(value) /* keep */ > -1"></div>
  <div v-if="array.indexOf(value, (/* keep */ 0)) !== -1"></div>
  <div v-if="/* keep */ array.indexOf(value) > -1"></div>
  <div v-if="text.indexOf('foo') < -1"></div>
  <div v-if="text.indexOf('foo') <= -2"></div>
  <div v-if="text.indexOf('foo') !== -start"></div>
  <div v-if="text.indexOf('foo') !== 1"></div>
  <div v-if="text.indexOf('foo') === -2"></div>
  <div v-if="!text.indexOf('foo') === 1"></div>
  <div v-if="null.indexOf('foo') !== 1"></div>
  <div v-if="array.indexOf(value, 0, flag) !== -1"></div>
  <div v-if="_.indexOf(array, value) !== -1"></div>
  <div v-if="lodash.indexOf(array, value) !== -1"></div>
  <div v-if="underscore.indexOf(array, value) !== -1"></div>
</template>
