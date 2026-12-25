<template>
  <button @click="load().then(value => use(value))">{{ load().then(value => value) }}</button>
</template>

<script lang="ts">
import { defineComponent } from 'vue';

declare function load(): Promise<string>;
declare function use(value: unknown): void;

export default defineComponent({
  methods: {
    run() {
      load().then(value => use(value));
      load().then(value => {
        use(value);
        use(this);
      });
      load().catch(error => use(error));
      load().then(await1 => use(await1));
      ({ then() {} }).then();
    },
  },
});
load().then(value => use(value));
</script>

<script setup lang="ts">
load().then(value => use(value));
  load().then(value => {
    use(value);
  });
const kept = load().then(value => value);
void load().then(value => use(value));
</script>
