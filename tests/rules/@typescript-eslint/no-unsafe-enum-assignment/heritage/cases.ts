// The types a class extends, with parentheses around them, and a comment after a decorator.
declare const dec: any;
enum Status {
  On,
  Off,
}
class Base {
  status: Status = Status.On;
  other: number = 1;
  get read(): Status {
    return Status.On;
  }
}
class Generic<T> {
  value?: T;
  status: Status = Status.On;
}
class Plain extends Base {
  status = 1;
}
class Parenthesized extends (Base) {
  status = 1;
  other = Status.Off;
}
class Twice extends ((Base)) {
  status = 1;
}
class Asserted extends (Base as typeof Base) {
  status = 1;
}
class Arguments extends (Generic)<string> {
  status = 1;
}
class Commented {
  @dec
  // between
  line(): Status {
    return 1;
  }
  @dec /* one */ @dec /* two */
  block(status: Status = 1) {
    return status;
  }
}
void [Plain, Parenthesized, Twice, Asserted, Arguments, Commented];
