import { defineComponent } from 'vue'
export default defineComponent({
  props: { a: Object, b: { type: Array }, c: { type: Object as PropType<{}> } }
})
