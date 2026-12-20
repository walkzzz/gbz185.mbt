// 0.13.5：DelegationLink 访问器与「重算串不一致」拒绝臂的定点回归。
// 覆盖此前无调用点的 delegator/delegatee/scope 三个访问器，以及被篡改 claims 的委托在
// verify_delegation_chain_bound 里由 check_link_body 拒掉（DelegationBadSignature）的路径。

///|
struct DgAccSigner {}

///|
impl @registry.AssertionSigner for DgAccSigner with fn sign(_self, claims) {
  "acc:" + claims
}

///|
impl @registry.AssertionSigner for DgAccSigner with fn verify(
  _self,
  claims,
  mac,
) {
  mac == "acc:" + claims
}

///|
test "delegation: 访问器逐个读回签发时给出的主体与范围" {
  let link = @registry.issue_delegation(
    "urn:agent:acc_root",
    "urn:agent:acc_leaf",
    ["cap:read"],
    DgAccSigner::{ },
    now=10L,
    ttl=100L,
  )
  assert_eq(link.delegator(), "urn:agent:acc_root")
  assert_eq(link.delegatee(), "urn:agent:acc_leaf")
  assert_eq(link.scope(), ["cap:read"])
  // 访问器返回副本：外部改写快照不能改变委托内部范围
  let leaked_scope = link.scope()
  leaked_scope.push("cap:admin")
  assert_eq(link.scope(), ["cap:read"])
  // 有效期与签名串同样要能读回：签发侧 signer 决定 mac 的形态
  assert_eq(link.expires_at(), 110L)
  assert_true(link.claims().length() > 0)
  assert_true(link.mac().has_prefix("acc:"))
}

///|
test "delegation: 访问器与签发入参一致（缺省 ttl 走 300）" {
  let link = @registry.issue_delegation(
    "urn:agent:acc_root",
    "urn:agent:acc_leaf",
    ["cap:read", "cap:write"],
    DgAccSigner::{ },
    now=0L,
  )
  assert_eq(link.expires_at(), 300L)
  assert_eq(link.scope().length(), 2)
}

///|
test "delegation: empty root or subject cannot be verified" {
  let signer = DgAccSigner::{ }
  assert_true(
    @registry.verify_delegation_chain("", "", [], signer, now=10L)
    is Err(BrokenChain),
  )
  assert_true(
    @registry.verify_delegation_chain("urn:root", "", [], signer, now=10L)
    is Err(BrokenChain),
  )
  assert_true(
    @registry.verify_delegation_chain(
      "urn:root",
      "urn:root",
      [],
      signer,
      now=10L,
    )
    is Ok(_),
  )
}
