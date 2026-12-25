interface I { a(): void }
class Base { a() {} c = () => {}; accessor d = () => {}; }
class A implements I { a() {} private b() {} #c() {} field = () => {}; }
class B extends Base { override a() {} override c = () => {}; override accessor d = () => {}; e() {} }
class C { a() {} }
const D = class implements I { a() {} static inner = class { a() {} }; };
class E extends Base implements I { override a() {} other() { return class { a() {} }; } }
