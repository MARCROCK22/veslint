<script module lang="ts">
  class BaseA {
    protected hidden(...args: string[]) { return args.length; }
    same(...args: number[]) { return args.length; }
  }
  class ChildA extends BaseA {
    hidden(...args: string[]) { return super.hidden(...args); }
    same(...args: number[]) { return super.same(...args); }
  }
</script>
<script lang="ts">
  class BaseB {
    protected hidden(...args: string[]) { return args.length; }
    same(...args: number[]) { return args.length; }
  }
  class ChildB extends BaseB {
    hidden(...args: string[]) { return super.hidden(...args); }
    same(...args: number[]) { return super.same(...args); }
  }
</script>
<button onclick={() => { class Inner extends BaseB { same(...args: number[]) { return super.same(...args); } hidden(...args: string[]) { return super.hidden(...args); } } }}>a</button>
