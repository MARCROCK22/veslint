// A script: its declarations are of the global scope.
var window: any = {};
window.a = 1;
globalThis.a = 1;
declare var self: any;
self.a = 1;
