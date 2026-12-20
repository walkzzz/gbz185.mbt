// registry 审计链篡改定位白盒测试：直接改写内部 entries 数组（公开 entries() 已返回快照，
// 白盒测试才能模拟持久化存储被外部篡改的场景）。

///|
struct WbAuditDigest {}

///|
impl EventDigest for WbAuditDigest with fn digest(_self, body) {
  "h:" + body.length().to_string() + ":" + body
}

///|
test "audit wb: 改写任一条目正文即被定位" {
  let chain = AuditChain::new()
  let _ = chain.append(WbAuditDigest::{ }, "login:urn:a")
  let _ = chain.append(WbAuditDigest::{ }, "assert:urn:a")
  let _ = chain.append(WbAuditDigest::{ }, "authorize:urn:a")
  let e = chain.entries[1]
  chain.entries[1] = {
    seq: e.seq,
    prev: e.prev,
    body: "assert:urn:evil",
    mac: e.mac,
  }
  assert_eq(chain.first_tampered(WbAuditDigest::{ }), Some(1))
  assert_false(chain.verify(WbAuditDigest::{ }))
}

///|
test "audit wb: 破坏链接（改 prev/seq）同样被发现" {
  let chain = AuditChain::new()
  let _ = chain.append(WbAuditDigest::{ }, "e0")
  let _ = chain.append(WbAuditDigest::{ }, "e1")
  let e = chain.entries[1]
  chain.entries[1] = { seq: e.seq, prev: "deadbeef", body: e.body, mac: e.mac, }
  assert_eq(chain.first_tampered(WbAuditDigest::{ }), Some(1))
  let f = chain.entries[0]
  chain.entries[0] = { seq: 7, prev: f.prev, body: f.body, mac: f.mac, }
  assert_eq(chain.first_tampered(WbAuditDigest::{ }), Some(0))
}

///|
test "audit wb: 链尾被截断（entries 缩短但链头未回退）同样被判篡改" {
  let chain = AuditChain::new()
  let _ = chain.append(WbAuditDigest::{ }, "e0")
  let _ = chain.append(WbAuditDigest::{ }, "e1")
  let _ = chain.append(WbAuditDigest::{ }, "e2")
  let dropped = chain.entries.pop()
  assert_true(dropped is Some(_))
  assert_eq(chain.first_tampered(WbAuditDigest::{ }), Some(2))
  assert_false(chain.verify(WbAuditDigest::{ }))
}
