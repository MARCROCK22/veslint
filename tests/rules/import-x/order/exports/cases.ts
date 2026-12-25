// `exports.a = a` moves only past other exports (4.20.4).
exports.c = 1;
exports.b = 2;
exports.a = 3;
const value = 1;
exports.f = 4;
module.exports.e = value;
console.log(value);
exports.d = 5;
{
	exports.z = 1;
	exports.y = 2;
}
export {};
