// GB/Z 185.3 §7.2 c) 审计日志防篡改回归：哈希链完整性、篡改定位。

///|
struct AuDigest {}

///|
impl @registry.EventDigest for AuDigest with fn digest(_self, body) {
  // 测试用确定性摘要：不追求抗碰撞，只要求「输入变则输出变」
  "h:" + body.length().to_string() + ":" + body
}

///|
test "audit: 追加三条后整链可验证，链头随内容变化" {
  let chain = @registry.AuditChain::new()
  assert_eq(chain.len(), 0)
  assert_eq(chain.head(), @registry.audit_genesis())
  let _ = chain.append(AuDigest::{ }, "login:urn:a")
  let _ = chain.append(AuDigest::{ }, "assert:urn:a")
  let head2 = chain.head()
  let _ = chain.append(AuDigest::{ }, "authorize:urn:a")
  assert_eq(chain.len(), 3)
  assert_true(chain.verify(AuDigest::{ }))
  assert_false(head2 == chain.head())
  assert_eq(chain.first_tampered(AuDigest::{ }), None)
}

///|
test "audit: entries 返回快照，外部改写不会影响内部链" {
  let chain = @registry.AuditChain::new()
  let _ = chain.append(AuDigest::{ }, "login:urn:a")
  let _ = chain.append(AuDigest::{ }, "assert:urn:a")
  let _ = chain.append(AuDigest::{ }, "authorize:urn:a")
  let arr = chain.entries()
  let e = arr[1]
  arr[1] = { seq: e.seq, prev: e.prev, body: "assert:urn:evil", mac: e.mac, }
  arr.clear()
  assert_eq(chain.entries().length(), 3)
  assert_true(chain.verify(AuDigest::{ }))
  assert_eq(chain.first_tampered(AuDigest::{ }), None)
}
