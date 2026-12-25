<script setup lang="ts">
const { items, foo, expected } = defineProps<{ items: string[]; foo: { length: number; width: number }; expected: boolean }>();
const array: number[] = [];
const sized = { length: -1 };
const isEmpty = !items.length;
function setup() {
  return array.length ? 1 : 0;
}
function method(...values: unknown[]) {
  if (foo.length) return values;
  return sized.length ? items.length && setup() : undefined;
}
</script>
<template>
  <p v-if="items.length">{{ items.length }}</p>
  <p v-else-if="array.length">{{ items.length ? 'a' : 'b' }}{{ !items.length }}{{ items.length && expected }}</p>
  <p v-else-if="foo.length && expected">{{ items.length && items.length > 0 }}{{ items.length > 0 && items.length }}</p>
  <p v-else v-show="array.length || foo.width"></p>
  <p v-not-if="foo.length" :width="foo.length" hidden="!foo.length"></p>
  <p v-SHoW="foo.length"></p>
  <p v-if="foo.notLength || foo.width && foo.length"></p>
  <p :hidden="foo.length >= 1" @click="foo.length >= 1"></p>
  <p v-bind:hidden="0 === foo.length" @click="method($event, foo.length >= 1)"></p>
  <p :hidden="Boolean(foo.length)" @click="() => !array.length"></p>
  <p :hidden="!foo.length" @click="() => { method(!array.length); }"></p>
  <p :hidden="Boolean(!!foo.length)" @click="!array.length; method()"></p>
  <button @click="setup()
Boolean(array.length) === expected"></button>
  <button @click="() => {setup()
Boolean(array.length) === expected}"></button>
  <button @click="function () {setup()
Boolean(array.length) === expected}"></button>
  <button @click="setup()
![1].length"></button>
  <button @click="setup()
!([1].length)"></button>
  <button @click="items.length && setup()" @focus="if (items.length) setup()"></button>
  <div>{{ (() => { setup()
![1].length })() }}</div>
  <div v-if="expected === Boolean(array.length)"></div>
  <div v-if="expected === !array.length"></div>
  <div v-if="array.length /* keep */ >= 1"></div>
  <div v-if="! /* keep */ array.length"></div>
  <div v-if="Boolean(/* keep */ array.length)"></div>
  <div v-if="/* keep */ array.length"></div>
  <div v-if="(array.length)"></div>
  <div v-if="array.length as number"></div>
  <div v-if="[].length"></div>
  <div v-if="[1].length && { length: -1 }.length"></div>
  <div v-if="sized.length"></div>
  <p v-for="item in Boolean(items.length) ? items : []" :key="item">{{ item.length ? item : '' }}</p>
  <p v-for="item of!items.length ? [] : items" :key="item"></p>
  <p v-for="(item, index) in items" :key="index" :title="item.length ? item : `${!item.length}`"></p>
  <slot v-slot="{ a = !items.length }">{{ a }}</slot>
  <p :title="((length) => !length.length)('')" :[`a${!items.length}`]="1"></p>
  <p :title="((Boolean) => Boolean(items.length))(String)"></p>
  <p :a="items.length &gt;= 1" :b="items&#46;length ? 1 : 0" :c="0 &lt; items['&#97;'].length">{{ items.length &gt;= 1 }}</p>
  <p :a='items["a"].length ? 1 : 0' :b=!items.length :c="typeof(!items.length)"></p>
  <p :a="{ length: 1 }.length ? 1 : 0" :b="() => Boolean({ length: 1 }.length)" :c="(function () {}).length ? 1 : 0"></p>
  <p v-if="expected in!items.length"></p>
</template>
<style>
p { width: v-bind("items.length ? 1 : 0"); }
</style>
