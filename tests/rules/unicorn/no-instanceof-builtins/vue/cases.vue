<script setup lang="ts">
const { value, array, expected } = defineProps<{ value: unknown; array: unknown[]; expected: boolean }>();
const inScript = [value instanceof Array, value instanceof Function, value instanceof String];
function read(...values: unknown[]) {
  return values.some((item) => expected === item instanceof Function) || inScript;
}
</script>
<template>
  <div v-if='value instanceof Function'></div>
  <div v-if="value instanceof Function">{{ value instanceof Function }}{{value instanceof Number}}</div>
  <div v-if='value instanceof String' :a="value instanceof String" :b=value></div>
  <div v-if="read(/* keep */) instanceof Array"></div>
  <div v-if="expected === (/* keep */ value) instanceof Function"></div>
  <div v-if="expected === value instanceof Function"></div>
  <div v-if="expected === value instanceof Number"></div>
  <button @click="read()
value instanceof Function instanceof Object"></button>
  <button @click="() => {read()
value instanceof Function instanceof Object}"></button>
  <button @click="function () {read()
value instanceof Function instanceof Object}"></button>
  <button @click="read()
value instanceof Number === expected"></button>
  <button @click="read(value instanceof Array, value instanceof Function)" @focus="value instanceof Array"></button>
  <button @click="() => value instanceof BigInt" @focus="(event) => { read(value instanceof Symbol, event instanceof Array); }"></button>
  <button @click="read(expected === value instanceof Symbol)" @focus="() => read(expected === value instanceof Symbol)"></button>
  <div v-if="array instanceof Array" v-for="element of array"></div>
  <div v-if="(( (( array )) instanceof (( Array )) ))" v-for="element of array"></div>
  <div v-for="element of value instanceof Array ? value : []" :key="String(element)">{{ element instanceof Boolean }}</div>
  <div v-for="(element, index) in(value)instanceof Array ? [value] : array" :key="index"></div>
  <div>{{(( (( array )) instanceof (( Array )) )) ? array.join(" | ") : array}}</div>
  <div v-if="value instanceof (/* keep */ Function)"></div>
  <div v-if="value instanceof (/* keep */ String)"></div>
  <div v-if="value instanceof (/* keep */ Array)"></div>
  <div v-if="value /* moved */ instanceof Array || value instanceof /* moved */ Number"></div>
  <div v-if="value instanceof window.Array || value instanceof globalThis.Array || value instanceof self.Function"></div>
  <div v-if="((window) => value instanceof window.Array)(1)"></div>
  <div v-if="value instanceof Error || value instanceof Map || value instanceof Object"></div>
  <div v-if="array.length + 1 instanceof Function || (value as object) instanceof Array"></div>
  <div :a="read('&lt;')&#32;instanceof Array" :b="(value,&quot;a&#34;)instanceof&#32;Function" :c="value
    instanceof
    Array">{{ read('&lt;') instanceof Array }}</div>
  <slot v-slot="{ a = value instanceof Array }">{{ a }}</slot>
  <div :title="`${value instanceof Array}`" :[`a${value}`]="typeof(value instanceof Function)"></div>
</template>
<style>
div { width: v-bind("value instanceof Array ? 1 : 0"); }
</style>
