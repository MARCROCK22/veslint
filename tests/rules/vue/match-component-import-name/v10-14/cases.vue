<script lang="ts">
import type { TypeOnly } from './types'
import Foo from './Foo.vue'
import Bar from './Bar.vue'
import FooBar from './FooBar.vue'
import Other from './Other.vue'
function later() { const Inner = 1 }
export default {
  components: {
    Foo: Bar,
    foo: Bar,
    'foo-bar': Other,
    fooBar: Other,
    FooBar: Other,
    Missing: Other,
    Inner: Other,
    TypeOnly: Other,
    Bar,
  }
}
</script>
