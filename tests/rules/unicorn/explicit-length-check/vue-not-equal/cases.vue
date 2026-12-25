<template>
  <p v-if="items.length">{{ !items.length }}{{ items.length > 0 }}{{ items.length !== 0 }}</p>
  <button @click="setup()
![1].length" @focus="!([1].length)"></button>
  <p v-for="item of!items.length ? [] : items" :key="item"></p>
</template>
<script lang="ts">
export default {
  data: () => ({ items: [''] }),
  methods: {
    setup() {
      return this.items.length ? 1 : [].length;
    },
  },
};
</script>
