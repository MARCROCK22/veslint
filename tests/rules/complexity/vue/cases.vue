<script lang="ts">
export const a = (x: number) => (x ? 1 : 2);
export default {
  methods: {
    choose(x: number) {
      return x || 1;
    },
  },
};
</script>
<script setup lang="ts">
const count = 1;
function pick(x = 1) {
  if (x) return count;
  return 2;
}
class Local {
  field = count || 1;
  static { count && 1; }
}
</script>
<template>
  <p v-if="count && pick()" @click="() => count || pick()">{{ count ? 1 : 2 }}</p>
</template>
