<script lang="ts">
export const inModule = [`{this}`, `{unknown}`];
export default { name: 'cases' };
</script>
<script setup lang="ts">
const name = 'x';
function tag(strings: TemplateStringsArray) { return strings.join(''); }
defineProps<{ shown: boolean }>();
const all = [`{name}`, `a $name} b`, `${name} {name.length}`, `{ name }`, `{this}`, `{unknown}`, tag`{name}`, '{name}'];
function use(...values: unknown[]) {
  return [all, values];
}
function read(value = `{name}`) {
  use(`{name}`, `a $name} b`, `${name} {name.length}`, `{ name }`, `{this}`, `{unknown}`, tag`{name}`, '{name}');
  return value;
}
</script>
<template>
  <p v-if="shown" :title="`{name}`" @click="use(`a $name} b`)">{{ `${name} {name.length}` }}</p>
  <p v-else :[`a${1}`]="`{ name }`" @click="() => { read(); use(`{this}`); }">{{ use(`{unknown}`) }}</p>
  <p v-if="shown" :title="tag`{name}`" @click="use('{name}')">{{ `{name}` }}</p>
  <p v-else :[`a${1}`]="`a $name} b`" @click="() => { read(); use(`${name} {name.length}`); }">{{ use(`{ name }`) }}</p>
  <p :title="`{name}`">{{ `{name}` }}</p>
  <p :title="`a $name} b`">{{ `a $name} b` }}</p>
  <p :title="`${name} {name.length}`">{{ `${name} {name.length}` }}</p>
  <p :title="`{ name }`">{{ `{ name }` }}</p>
  <p :title="`{this}`">{{ `{this}` }}</p>
  <p :title="`{unknown}`">{{ `{unknown}` }}</p>
  <p :title="tag`{name}`">{{ tag`{name}` }}</p>
  <p :title="'{name}'">{{ '{name}' }}</p>
  <p v-for="item in [`{this}`]" :key="String(item)" v-bind="{ a: `{unknown}` }" :style="{ color: tag`{name}` }"></p>
  <slot v-slot="{ a = '{name}' }">{{ a }}</slot>
  <p title="0XaB 1E3 no ... {name} \u00A0   \x41">0XaB 12345 no ... -> {name} \u00A0   \x41</p>
</template>
