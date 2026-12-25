<script lang="ts">
declare const many: string[] | undefined;
export const all = [...many ?? []];
</script>
<script setup lang="ts">
const { list, other, flag } = defineProps<{ list?: string[]; other: string[]; flag: boolean }>();
const items = [...list ?? other];
function read(...all: unknown[]) {
  return String(all);
}
</script>
<template>
  <p :title="read(...list ?? other)" v-bind="{ ...flag ? { id: 'ñ 😀' } : {} }">{{ [...list || other] }}{{ items }}</p>
  <p :title="read(...(list ?? other))">{{ [...other] }}{{ [...(list || other)] }}</p>
  <button @click="read(...list ?? other)" v-bind="{...flag &amp;&amp; { id: 'a' }}"></button>
  <button @click="() => read(...flag ? [...list || other] : other)"></button>
  <button @click="read(.../* one */ list ?? other /* two */); read(...
    // @ts-ignore
    list ?? other)"></button>
  <i v-for="item of [...list ?? other]" :key="item">{{ read(...item + 'a') }}</i>
  <i :title="read([...&#40;list || other&#41;])" :class="[...&#40;list&#41; || other]"></i>
</template>
