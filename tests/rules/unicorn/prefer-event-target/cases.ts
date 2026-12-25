import { EventEmitter as Renamed } from 'eventemitter3';
class A extends EventEmitter {}
const B = class extends EventEmitter<{ a: [] }> {};
const C = new EventEmitter();
const D = new (EventEmitter)();
class E extends (EventEmitter) {}
class F extends (EventEmitter as any) {}
class G extends Renamed {}
new EventEmitter<string>;
class H extends events.EventEmitter {}
class I implements EventEmitter {}
type J = EventEmitter;
function f(EventEmitter: any) {
  return new EventEmitter();
}
function g({ EventEmitter = 1 }: any) {
  return new EventEmitter();
}
async function h() {
  const { EventEmitter } = await import('eventemitter3');
  class A extends EventEmitter {}
  {
    const { EventEmitter = 1 } = require('eventemitter3');
    new EventEmitter();
  }
  {
    let { EventEmitter } = require('eventemitter3');
    new EventEmitter();
  }
  {
    const { EventEmitter: Other } = require('eventemitter3');
    const { Other: EventEmitter } = require('eventemitter3');
    new EventEmitter();
  }
  {
    const EventEmitter = (await import(`@angular/core`)).EventEmitter;
    new EventEmitter();
  }
  {
    const EventEmitter = require('eventemitter3')['EventEmitter'];
    new EventEmitter();
  }
  {
    const EventEmitter = require('eventemitter3')?.EventEmitter;
    new EventEmitter();
  }
  {
    const EventEmitter = require?.('eventemitter3').EventEmitter;
    new EventEmitter();
  }
  {
    const EventEmitter = require('eventemitter3', 1).EventEmitter;
    new EventEmitter();
  }
  {
    const EventEmitter = require('events').EventEmitter;
    new EventEmitter();
  }
}
