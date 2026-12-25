<script lang="ts">
import { nextTick, nextTick as nt } from 'vue'
export default {
  methods: { nextTick: null },
  data() {
    const x = { nextTick: 1, nt }
    const y = { nextTick }
    this.nextTick
    other.nextTick
    nextTick
    nt
    return x
  },
  async mounted() {
    nextTick()
    await nt()
    const { nextTick: renamed } = other
  }
}
</script>
