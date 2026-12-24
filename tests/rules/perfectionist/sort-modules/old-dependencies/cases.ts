enum B { b = 1 }
enum A { a = B.b }
class Uses { static value = Used.other; method() { return new Later(); } static run() { return Ran; } }
class Used { static other = 1; }
class Later {}
class Ran {}
class Arrow { property = () => After; static other = () => Again; }
class After {}
class Again {}
export { A, Uses, Arrow };
