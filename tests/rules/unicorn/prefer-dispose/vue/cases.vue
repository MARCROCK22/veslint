<template>
  <p @click="() => { const file = open(); try { use(file); } finally { file.close(); } }">a</p>
</template>

<script lang="ts">
interface Resource extends Disposable { close(): void }
declare function open(): Resource;
declare function openPlain(): { close(): void };
declare function use(value: unknown): void;
const shared = open();
try {
  use(shared);
} finally {
  shared.close();
}
export default {
  methods: {
    run() {
      const file = open();
      try {
        use(file);
      } catch (error) {
        use(error);
      } finally {
        file.close();
      }
    },
  },
};
</script>

<script setup lang="ts">
const file = open();
try {
  use(file);
} finally {
  file.close();
}
const plain = openPlain();
try {
  use(plain);
} finally {
  plain.close();
}
</script>
