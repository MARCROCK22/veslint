declare const Inject: any, Other: any;
class Groups {
  constructor(
    public a: string,
    private z: string,
    protected b: string,
    @Inject() c: string,
    @Inject() d: string,
    @Other e: string,
    readonly f: string,
    private readonly g: string,
    h: string,
  ) {}
}
