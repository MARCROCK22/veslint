<template>
  <p>{{ msg }}</p>
</template>

<script lang="ts">
async function later (): Promise<number> {

  return Promise.resolve(1);

}
const message = "hello";
later();
export default {data: () => ({msg: message})};
</script>
