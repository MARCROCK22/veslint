declare const App: any;
declare const props: any;
declare function doSomething(): void;
export class A {
  doSomething = () => {};
  handleChange = () => {};
  render() {
    return (
      <div>
        <App onChange={this.doSomething} />
        <App onChange={this.handleChange} />
        <App only={this.handleChange} />
        <App change={this.handleChange} />
        <App onChange={props.onChange} />
        <App onChange={props.foo.handle2Change} />
        <App onChange={doSomething} />
        <App onChange={() => this.doSomething()} />
        <App ref={this.handleChange} />
        <App.Item onChange={this.  doSomething} />
      </div>
    );
  }
}
