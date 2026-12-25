<script setup lang="ts">
import { toRef } from 'vue'
const props = defineProps<{ foo: string, bar: string, baz: string }>()
const foo = toRef(props, `foo`)
const bar = toRef(props, `other`)
const baz = toRef(props, `b${1}`)
</script>
