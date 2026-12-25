<script module lang="ts">
  class StaticA {
    static a = 1;
    static b() { return StaticA.a; }
  }
  class SubA extends StaticA { static c() { return StaticA.b(); } }
</script>
<script lang="ts">
  class StaticB {
    static a = 1;
    static b() { return StaticB.a; }
  }
  class SubB extends StaticB { static c() { return StaticB.b(); } }
</script>
<button onclick={() => { class Inner { static a = 1; static b() { return Inner.a; } } }}>a</button>
