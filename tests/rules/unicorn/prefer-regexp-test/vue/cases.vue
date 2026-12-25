<script lang="ts">
declare const other: string;
export const known = !other.match(/a/);
</script>
<script setup lang="ts">
const { text, pattern, any } = defineProps<{ text: string; pattern: RegExp; any: any }>();
const found = !text.match(/ñ 😀/);
const index = text.search(/a/) !== -1;
function read(...all: unknown[]) {
  return String(all);
}
</script>
<template>
  <p v-if="text.match(/a/)" v-show="/a/.exec(text)" :title="String(text.search(/a/) === -1)">ñ 😀 {{ found }}{{ index }}</p>
  <p v-else-if="any.match(/a/).length > 0">{{ text.search(/a/) !== -1 }}{{ !pattern.exec(text) }}</p>
  <p v-if="text.match(pattern) &amp;&amp; text.match(/&amp;/)">{{ text.search(pattern) &gt;= 0 }}</p>
  <button @click="text.match(/a/) && read()"></button>
  <button @click="if (text.match(/a/)) read(); if (/a/.exec(text)) read()"></button>
  <button @click="() => text.search(/a/) !== -1"></button>
  <button @click="() => { if (text.search(pattern) === -1) read(!/a/.exec(text)); }"></button>
  <button @click="return(text).search(/a/) === -1"></button>
  <i v-for="item of (text.match(/a/) ? [text] : [])" :key="item">{{ !item.match(/a/) }}{{ text.search(/a/) /* one */ !== -1 }}</i>
  <i :class="{ a: !text.match(/a/), b: text.match(/a/) }" :title="any.match(/a/)?.length ? 'a' : 'b'"></i>
  <i v-if="any.match(/a/).length"></i>
  <button @click="read()
text.search(/x/) !== -1"></button>
  <button @click="read()
text.match(/x/) ? read() : read(text)"></button>
  <button @click="if (found) read();
text.search(/x/) !== -1"></button>
  <i>{{ (() => { read()
text.search(/x/) !== -1 })() }}</i>
  <i v-if="text.search(/x/) === /* keep */ -1"></i>
  <i v-if="any.match(/x/) /* keep */ .length"></i>
  <i v-if="any.match(/x/).length /* keep */ > 0"></i>
</template>
