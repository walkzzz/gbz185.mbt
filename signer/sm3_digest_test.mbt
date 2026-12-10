// 审计链摘要实现回归：Sm3EventDigest 必须与 sm3_hex 同值且确定。

///|
fn sm3_of(d : @signer.Sm3EventDigest, s : String) -> String {
  @registry.EventDigest::digest(d, s)
}

///|
test "sm3 digest: 国标向量 abc 与确定性" {
  let d = @signer.Sm3EventDigest::new()
  let h = sm3_of(d, "abc")
  assert_eq(
    h, "66c7f0f462eeedd9d1f2d46bdc10e4e24167c4875cf2f7a2297da02b8f4ba8e0",
  )
  assert_eq(sm3_of(d, "abc"), h)
  assert_false(sm3_of(d, "abd") == h)
  assert_eq(h.length(), 64)
}
