declare const call: any;
export const only = () => {
  call();
  call();
  function inner() { call(); call(); }
  call(function () { call(); call(); });
};
