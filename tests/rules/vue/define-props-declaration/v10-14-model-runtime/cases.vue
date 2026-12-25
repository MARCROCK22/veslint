<script setup lang="ts">
const a = defineModel()
const b = defineModel('b')
const c = defineModel({ type: String })
const d = defineModel('d', { type: String })
const e = defineModel<string>()
const f = defineModel<string>('f', { required: true })
const [g, modifiers] = defineModel<string, 'trim'>('g')
const props = defineProps({ x: String })
</script>
