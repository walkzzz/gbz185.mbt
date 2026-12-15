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
test "audit: 改写任一条目正文即被定位" {
  let chain = @registry.AuditChain::new()
  let _ = chain.append(AuDigest::{ }, "login:urn:a")
  let _ = chain.append(AuDigest::{ }, "assert:urn:a")
  let _ = chain.append(AuDigest::{ }, "authorize:urn:a")
  let arr = chain.entries()
  let e = arr[1]
  arr[1] = { seq: e.seq, prev: e.prev, body: "assert:urn:evil", mac: e.mac, }
  assert_eq(chain.first_tampered(AuDigest::{ }), Some(1))
  assert_false(chain.verify(AuDigest::{ }))
}

///|
test "audit: 破坏链接（改 prev/seq）同样被发现" {
  let chain = @registry.AuditChain::new()
  let _ = chain.append(AuDigest::{ }, "e0")
  let _ = chain.append(AuDigest::{ }, "e1")
  let arr = chain.entries()
  let e = arr[1]
  arr[1] = { seq: e.seq, prev: "deadbeef", body: e.body, mac: e.mac, }
  assert_eq(chain.first_tampered(AuDigest::{ }), Some(1))
  let arr2 = chain.entries()
  let f = arr2[0]
  arr2[0] = { seq: 7, prev: f.prev, body: f.body, mac: f.mac, }
  assert_eq(chain.first_tampered(AuDigest::{ }), Some(0))
}

///|
test "audit: 链尾被截断（entries 缩短但链头未回退）同样被判篡改" {
  let chain = @registry.AuditChain::new()
  let _ = chain.append(AuDigest::{ }, "e0")
  let _ = chain.append(AuDigest::{ }, "e1")
  let _ = chain.append(AuDigest::{ }, "e2")
  let arr = chain.entries()
  let dropped = arr.pop()
  assert_true(dropped is Some(_))
  // 三条记录的正文都自洽，但链头仍指向被删掉的那条：这就是「删尾不留痕」
  assert_eq(chain.first_tampered(AuDigest::{ }), Some(2))
  assert_false(chain.verify(AuDigest::{ }))
}
