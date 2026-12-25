declare const cond: boolean;
function a() { if (cond) return undefined; return 1; }
function b() { if (cond) return undefined; return; }
function c() { if (cond) return void 0; return; }
function d() { if (cond) return void 0; return 1; }
function e() { if (cond) return undefined; }
function f() { if (cond) return 1; return undefined; }
function g() { if (cond) return (undefined); return 1; }
function h() { if (cond) return undefined as undefined; return; }
function i() { if (cond) return undefined!; return; }
function j() { if (cond) return !0; return void 0; }
function k() { if (cond) return 1; }
const l = async () => { if (cond) return; return undefined; };
