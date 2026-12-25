<script setup lang="ts">
import { watch, watchEffect } from 'vue';
watch<string>(source, callback);
watchEffect(callback);
defineExpose({ foo });
defineOptions({ inheritAttrs: false });
globalThis.value = 1;
</script>
<script lang="ts">
import { defineComponent } from 'vue';
runSideEffectOnce();
export default defineComponent({ setup: initialize() });
</script>
