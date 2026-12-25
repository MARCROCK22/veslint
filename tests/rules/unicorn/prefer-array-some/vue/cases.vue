<script setup lang="ts">
const { array, fn, ready } = defineProps<{ array: number[]; fn: (value: number) => boolean; ready: boolean }>();
const values = [1, 2, 3];
const found = values.find((value) => value > 1);
const foundLast = values.findLast((value) => value > 1);
const inScript = Boolean(found) || !foundLast || array.findIndex(fn) !== -1;
const unused = values.find((value) => value > 2);
const text = 'text';
function foo(...all: unknown[]) {
  const first = values.find((value) => value > 3);
  if (first) return array.filter(fn).length > 0;
  return inScript ? all : Boolean(unused);
}
</script>
<template>
  <p v-if="found">{{ unused }}</p>
  <div v-if="(() => { const found = values.find(fn); return Boolean(found); })()"></div>
  <div v-if="(() => { const found = [].find(fn); return Boolean(found); })()"></div>
  <button @click="() => { const found = values.findLast(fn); Boolean(found); }">Check</button>
  <div v-if="array.find(fn)" v-show="array.findLast(fn)"></div>
  <div v-else-if="ready && array.find(fn)">{{ array.find(fn) }}{{ array.find(fn) ? 1 : 0 }}{{ !array.find(fn) }}</div>
  <div v-if="array.filter(fn).length > 0"></div>
  <div v-if="array.filter(fn).length !== 0"></div>
  <div>{{ array.findIndex(value => value > 0) !== -1 }}</div>
  <div>{{ array.findIndex(value => value > 0) != -1 }}</div>
  <div>{{ array.findIndex(value => value > 0) > -1 }}</div>
  <div>{{ array.findIndex(value => value > 0) >= 0 }}</div>
  <div>{{ array.findIndex(value => value > 0) === -1 }}</div>
  <div>{{ array.findIndex(value => value > 0) == -1 }}</div>
  <div>{{ array.findIndex(value => value > 0) < 0 }}</div>
  <div>{{ array.findLastIndex(value => value > 0) !== -1 }}</div>
  <div>{{ array.findLastIndex(value => value > 0) != -1 }}</div>
  <div>{{ array.findLastIndex(value => value > 0) > -1 }}</div>
  <div>{{ array.findLastIndex(value => value > 0) >= 0 }}</div>
  <div>{{ array.findLastIndex(value => value > 0) === -1 }}</div>
  <div>{{ array.findLastIndex(value => value > 0) == -1 }}</div>
  <div>{{ array.findLastIndex(value => value > 0) < 0 }}</div>
  <div v-if="array.findIndex(value => value > 0) === -1"></div>
  <div>{{ (array.findIndex(fn)) /* keep */ === -1 }}</div>
  <div>{{ array.findIndex(fn) === /* keep */ -1 }}</div>
  <div>{{ array.findLastIndex(fn) === -1 }}</div>
  <div v-if="array.find(fn) /* keep */ !== undefined"></div>
  <div v-if="array.filter(value => value) /* keep */ .length > 0"></div>
  <div v-if="array.filter(value => value).length /* keep */ > 0"></div>
  <div v-if="[1].findIndex(value => value === 1) // keep
>= 0 && false"></div>
  <div v-if="array.findLastIndex(fn) // keep
=== -1 || ready"></div>
  <div :a="array.find(fn) !== undefined" :b="array.find(fn) == null" :c="(array.find(fn)) === undefined"></div>
  <div :a="array.filter(fn).length > 0" :b="((array.filter(value => value)).length) > (0)" @click="foo(array.find(fn))"></div>
  <button @click="foo()
array.findIndex(value => value > 0) === -1" @focus="ready
array.findIndex(value => value > 0) < 0 .valueOf()"></button>
  <button @click="ready
(array.findIndex(value => value > 0) < 0).valueOf()" @focus="if (array.find(fn)) foo()"></button>
  <button @click="() => { ready
array.findIndex(value => value > 0) === -1 }" @focus="const first = values.find(fn); Boolean(first)"></button>
  <p v-for="item of array.findIndex(value => value > 0) === -1 ? [] : array" :key="item">{{ item }}</p>
  <p v-for="item in array.find(fn) ? array : []" :key="item" :a="array.filter(value => value === item).length > 0"></p>
  <p v-if="'text'.find(fn) || text.find(fn) || new Set().find(fn) || values.find(fn)"></p>
  <p v-if="$array.filter(fn).length > 0 || array.filter(1).length > 0 || array.find<number>(fn)"></p>
  <p :a="array.findIndex(value =&gt; value &gt; 0) !== -1" :b="array.filter(value =&gt; value === '&lt;').length&#32;&gt; 0">{{ array.findIndex(value =&gt; value &gt; 0) === -1 }}</p>
  <p :a='((Boolean) => Boolean(array.find(fn)))(String)' :b=array.find(fn)==null></p>
  <slot v-slot="{ a = array.findIndex(fn) >= 0 }">{{ a }}</slot>
</template>
<style>
div { width: v-bind("array.findIndex(fn) >= 0 ? 1 : 0"); }
</style>
