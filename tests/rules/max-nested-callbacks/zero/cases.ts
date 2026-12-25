declare const call: any, param: any;
call(() => {
  call(function () {
    call(x => x);
  });
});
call(call(() => call(() => {})), async () => {});
new call(() => {
  new call(function* named() {
    call(() => {});
  });
});
(() => {
  call(() => {});
})();
(function () {
  (() => {
    call(() => {
      (() => call(() => {}))();
    });
  })();
})();
call(() => {
  const inner = () => {
    call(() => {});
  };
  function declared() {
    call(function () {});
  }
  class Local {
    method() {
      call(() => {});
    }
    @param(() => {}) field = call(() => {});
    static {
      call(() => {});
    }
  }
  const object = { a: () => call(() => {}), b() { call(() => {}); } };
  call([() => {}], { a: () => {} }, ...[() => {}]);
});
call(() => {
  call((() => {}) as any);
  call((() => {})!);
  call((() => {}) satisfies Function);
  call(<any>(() => {}));
  call?.(() => {});
  call?.a?.(function <T>(x: T) {});
  call((() => {}), ((function () {})));
  call`${() => {}}`;
  import(call(() => {}));
  call<(a: number) => void>(() => {});
});
