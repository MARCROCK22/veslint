<script setup lang="tsx">
import { ref, shallowRef } from 'vue'
const a = ref()
const b = shallowRef(null)
const c = ref<string>()
const d = ref(1)
</script>
