// 可执行入口只做转发：演示逻辑在 examples/echo_demo_lib（库包），
// 这样插桩构建不会为同一个 `main` 生成重复 file id（GAP-19）。
// The binary is a thin shell; the demo lives in examples/echo_demo_lib so that
// instrumented builds no longer emit a duplicate file id for the entry package.

///|
fn main {
  @echo_demo_lib.run()
}
