type Array = string;
const a = new Array(1, 2);
interface Shape {}
namespace Space { interface Array {} const b = Array(1, 2); }
export { a };
