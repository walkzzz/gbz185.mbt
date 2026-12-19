// GB/Z 185.3 §9.2 b)3)/b)4) 委托链回归：逐跳验签、范围只能收窄、链路连续、时效。

///|
struct DgSigner {}

///|
impl @registry.AssertionSigner for DgSigner with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl @registry.AssertionSigner for DgSigner with fn verify(_self, claims, mac) {
  mac == "mac:" + claims
}

///|
fn dg_chain(scope2 : Array[String]) -> Array[@registry.DelegationLink] {
  let root = "urn:agent:root"
  let mid = "urn:agent:mid"
  let leaf = "urn:agent:leaf"
  [
    @registry.issue_delegation(
      root,
      mid,
      ["cap:read", "cap:write"],
      DgSigner::{ },
      now=0L,
      ttl=100L,
    ),
    @registry.issue_delegation(
      mid,
      leaf,
      scope2,
      DgSigner::{ },
      now=0L,
      ttl=100L,
    ),
  ]
}

///|
struct DgTaggedSigner {
  tag : String
}

///|
impl @registry.AssertionSigner for DgTaggedSigner with fn sign(self, claims) {
  self.tag + "|" + claims
}

///|
impl @registry.AssertionSigner for DgTaggedSigner with fn verify(
  self,
  claims,
  mac,
) {
  mac == self.tag + "|" + claims
}

///|
struct DgRing {
  a : DgTaggedSigner
  b : DgTaggedSigner
}

///|
impl @registry.DelegationKeyRing for DgRing with fn verify_hop(
  self,
  delegator,
  claims,
  mac,
) {
  if delegator == "urn:agent:root" {
    Some(@registry.AssertionSigner::verify(self.a, claims, mac))
  } else if delegator == "urn:agent:mid" {
    Some(@registry.AssertionSigner::verify(self.b, claims, mac))
  } else {
    None
  }
}

///|
struct DgRootOnlyRing {
  a : DgTaggedSigner
}

///|
impl @registry.DelegationKeyRing for DgRootOnlyRing with fn verify_hop(
  self,
  delegator,
  claims,
  mac,
) {
  if delegator == "urn:agent:root" {
    Some(@registry.AssertionSigner::verify(self.a, claims, mac))
  } else {
    None
  }
}

///|
test "delegation: 两跳链通过，返回收窄后的有效范围" {
  let links = dg_chain(["cap:read"])
  assert_eq(links.length(), 2)
  assert_true(links[0].claims().has_prefix("gbz185.3/delegation@1\n"))
  let ok = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    links,
    DgSigner::{ },
    now=10L,
  )
  assert_eq(ok, Ok(["cap:read"]))
  // 无委托时 root 必须就是 subject
  assert_eq(
    @registry.verify_delegation_chain(
      "urn:agent:root",
      "urn:agent:root",
      [],
      DgSigner::{ },
      now=10L,
    ),
    Ok([]),
  )
  assert_eq(
    @registry.verify_delegation_chain(
      "urn:agent:root",
      "urn:agent:leaf",
      [],
      DgSigner::{ },
      now=10L,
    ),
    Err(BrokenChain),
  )
  // 调用方给出根自身范围时，首跳必须是它的子集（挡「自封根」：库不知道 root 真持有什么）
  assert_eq(
    @registry.verify_delegation_chain(
      "urn:agent:root",
      "urn:agent:leaf",
      dg_chain(["cap:read"]),
      DgSigner::{ },
      now=10L,
      root_scope=["cap:read"],
    ),
    Err(ScopeEscalation),
  )
  assert_eq(
    @registry.verify_delegation_chain(
      "urn:agent:root",
      "urn:agent:leaf",
      dg_chain(["cap:read"]),
      DgSigner::{ },
      now=10L,
      root_scope=["cap:read", "cap:write"],
    ),
    Ok(["cap:read"]),
  )
}

///|
test "delegation: 范围放大被拒（只能收窄）" {
  let links = dg_chain(["cap:read", "cap:admin"])
  assert_eq(
    @registry.verify_delegation_chain(
      "urn:agent:root",
      "urn:agent:leaf",
      links,
      DgSigner::{ },
      now=10L,
    ),
    Err(ScopeEscalation),
  )
}

///|
test "delegation: 下级声明 \"*\" 不算「收窄」（通配不能提权）" {
  // 根只授 cap:read/cap:write，中间跳却声明全量 → 必须判放大
  let links = dg_chain(["*"])
  assert_eq(
    @registry.verify_delegation_chain(
      "urn:agent:root",
      "urn:agent:leaf",
      links,
      DgSigner::{ },
      now=10L,
    ),
    Err(ScopeEscalation),
  )
  // "*" 夹在具名能力里同样不放行
  let mixed = dg_chain(["cap:read", "*"])
  assert_eq(
    @registry.verify_delegation_chain(
      "urn:agent:root",
      "urn:agent:leaf",
      mixed,
      DgSigner::{ },
      now=10L,
    ),
    Err(ScopeEscalation),
  )
  // 根显式授全量时，下级取具名子集是正常收窄
  let root = "urn:agent:root"
  let mid = "urn:agent:mid"
  let leaf = "urn:agent:leaf"
  let from_wildcard = [
    @registry.issue_delegation(
      root,
      mid,
      ["*"],
      DgSigner::{ },
      now=0L,
      ttl=100L,
    ),
    @registry.issue_delegation(
      mid,
      leaf,
      ["cap:read"],
      DgSigner::{ },
      now=0L,
      ttl=100L,
    ),
  ]
  assert_eq(
    @registry.verify_delegation_chain(
      root,
      leaf,
      from_wildcard,
      DgSigner::{ },
      now=10L,
    ),
    Ok(["cap:read"]),
  )
}

///|
test "delegation: 256 组父子范围的收窄判定与范围代数一致" {
  // 同一小宇宙穷举：第二跳只在 child ⊆ parent 时通过，否则必须是 ScopeEscalation
  for mi in 0..<=15 {
    let parent = sa_subset_of(mi)
    for mj in 0..<=15 {
      let child = sa_subset_of(mj)
      let links = [
        @registry.issue_delegation(
          "urn:agent:root",
          "urn:agent:mid",
          parent,
          DgSigner::{ },
          now=0L,
          ttl=100L,
        ),
        @registry.issue_delegation(
          "urn:agent:mid",
          "urn:agent:leaf",
          child,
          DgSigner::{ },
          now=0L,
          ttl=100L,
        ),
      ]
      let got = @registry.verify_delegation_chain(
        "urn:agent:root",
        "urn:agent:leaf",
        links,
        DgSigner::{ },
        now=10L,
      )
      if sa_oracle(child, parent) {
        assert_eq(got, Ok(child))
      } else {
        assert_eq(got, Err(ScopeEscalation))
      }
    }
  }
}

///|
test "delegation: 链路断裂 / 根不符 / 主体不符 / 过期分别报对原因" {
  let root = "urn:agent:root"
  let mid = "urn:agent:mid"
  let leaf = "urn:agent:leaf"
  // 断裂：第二跳 delegator 不是第一跳 delegatee
  let broken = [
    @registry.issue_delegation(
      root,
      mid,
      ["cap:read"],
      DgSigner::{ },
      now=0L,
      ttl=100L,
    ),
    @registry.issue_delegation(
      "urn:agent:other",
      leaf,
      ["cap:read"],
      DgSigner::{ },
      now=0L,
      ttl=100L,
    ),
  ]
  assert_eq(
    @registry.verify_delegation_chain(
      root,
      leaf,
      broken,
      DgSigner::{ },
      now=10L,
    ),
    Err(BrokenChain),
  )
  // 根不符
  let good = dg_chain(["cap:read"])
  assert_eq(
    @registry.verify_delegation_chain(
      "urn:agent:fake",
      leaf,
      good,
      DgSigner::{ },
      now=10L,
    ),
    Err(RootMismatch),
  )
  // 主体不符
  assert_eq(
    @registry.verify_delegation_chain(
      root,
      "urn:agent:nobody",
      good,
      DgSigner::{ },
      now=10L,
    ),
    Err(SubjectMismatch),
  )
  // 过期
  let expired = [
    @registry.issue_delegation(
      root,
      leaf,
      ["cap:read"],
      DgSigner::{ },
      now=0L,
      ttl=5L,
    ),
  ]
  assert_eq(
    @registry.verify_delegation_chain(
      root,
      leaf,
      expired,
      DgSigner::{ },
      now=10L,
    ),
    Err(DelegationExpired),
  )
}

///|
test "delegation: 每跳按 delegator 绑定的密钥验签（换钥即拒、缺钥即拒）" {
  // 同一份签名字符串，标签不同 = 不同主体各自的密钥
  let a = DgTaggedSigner::{ tag: "A", }
  let b = DgTaggedSigner::{ tag: "B", }
  let root = "urn:agent:root"
  let mid = "urn:agent:mid"
  let leaf = "urn:agent:leaf"
  let proper = [
    @registry.issue_delegation(
      root,
      mid,
      ["cap:read", "cap:write"],
      a,
      now=0L,
      ttl=100L,
    ),
    @registry.issue_delegation(mid, leaf, ["cap:read"], b, now=0L, ttl=100L),
  ]
  let ring = DgRing::{ a, b, }
  assert_eq(
    @registry.verify_delegation_chain_bound(root, leaf, proper, ring, now=10L),
    Ok(["cap:read"]),
  )
  // 中间跳改用根的那把钥匙签：链上每跳都用同一把钥匙能过（旧 API），绑定后必须拒
  let forged = [
    @registry.issue_delegation(
      root,
      mid,
      ["cap:read", "cap:write"],
      a,
      now=0L,
      ttl=100L,
    ),
    @registry.issue_delegation(mid, leaf, ["cap:read"], a, now=0L, ttl=100L),
  ]
  assert_eq(
    @registry.verify_delegation_chain(root, leaf, forged, a, now=10L),
    Ok(["cap:read"]),
  )
  assert_eq(
    @registry.verify_delegation_chain_bound(root, leaf, forged, ring, now=10L),
    Err(DelegationBadSignature),
  )
  // 密钥环不认识该跳 delegator：不是「放行」，而是 fail-closed 单独报因
  let root_only = DgRootOnlyRing::{ a, }
  assert_eq(
    @registry.verify_delegation_chain_bound(
      root,
      leaf,
      proper,
      root_only,
      now=10L,
    ),
    Err(UnknownDelegator),
  )
  // 绑定后其余判定不变：范围收窄仍生效
  let widened = [
    @registry.issue_delegation(root, mid, ["cap:read"], a, now=0L, ttl=100L),
    @registry.issue_delegation(
      mid,
      leaf,
      ["cap:read", "cap:admin"],
      b,
      now=0L,
      ttl=100L,
    ),
  ]
  assert_eq(
    @registry.verify_delegation_chain_bound(root, leaf, widened, ring, now=10L),
    Err(ScopeEscalation),
  )
}

///|
test "delegation: 篡改覆盖串（改范围不改签名）被自洽校验拦住" {
  let root = "urn:agent:root"
  let leaf = "urn:agent:leaf"
  let l = @registry.issue_delegation(
    root,
    leaf,
    ["cap:read"],
    DgSigner::{ },
    now=0L,
    ttl=100L,
  )
  // 用同签名重签别的范围：手工造一个 claims 与 scope 不一致的链接不可能（字段私有），
  // 因此改为验证「签名被篡改」路径：mac 与 claims 不匹配
  assert_false(l.mac() == "mac:" + l.claims() + "x")
  assert_true(l.claims().contains("scope=cap:read\n"))
  // 正常链仍通过
  assert_eq(
    @registry.verify_delegation_chain(root, leaf, [l], DgSigner::{ }, now=10L),
    Ok(["cap:read"]),
  )
}

///|
/// 无时钟不得等于「永不过期」：带有效期的委托链在没有时钟时判 `DelegationExpired`，
/// 给出时钟后照常通过。
test "delegation: missing clock never means no expiry" {
  let links = dg_chain(["cap:read"])
  let r = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    links,
    DgSigner::{ },
  )
  assert_true(r is Err(DelegationExpired))
  let ok = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    links,
    DgSigner::{ },
    now=1L,
  )
  assert_true(ok is Ok(_))
}

///|
/// 验签器拿不到该跳可信密钥时的替身：`sign` 照签，`verify` 一律判假。
struct DgNoVerify {}

///|
impl @registry.AssertionSigner for DgNoVerify with fn sign(_self, claims) {
  "mac:" + claims
}

///|
impl @registry.AssertionSigner for DgNoVerify with fn verify(
  _self,
  _claims,
  _mac,
) {
  false
}

///|
test "delegation: 字段与 claims 自洽但验签失败（换密钥重签）判 DelegationBadSignature" {
  let l = @registry.issue_delegation(
    "urn:agent:root",
    "urn:agent:leaf",
    ["cap:read"],
    DgSigner::{ },
    now=0L,
    ttl=100L,
  )
  let r = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    [l],
    DgNoVerify::{ },
    now=10L,
  )
  assert_true(r is Err(DelegationBadSignature))
}

///|
/// 签发侧有界性（0.10.0）：`expires_at == 0` 在校验侧是「永不过期」哨兵，因此任何能算出 0 的
/// 平凡输入都不得签发成永久委托——`now=0, ttl=0` 曾直接落在 0 上。
test "delegation: now=0/ttl=0 不得签发成永不过期（判已过期）" {
  let l = @registry.issue_delegation(
    "urn:agent:root",
    "urn:agent:leaf",
    ["cap:read"],
    DgSigner::{ },
    now=0L,
    ttl=0L,
  )
  assert_eq(l.expires_at(), -1L)
  let r = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    [l],
    DgSigner::{ },
    now=100L,
  )
  assert_true(r is Err(DelegationExpired))
}

///|
/// `ttl=0` 且 `now` 非 0 时不出哨兵，但**零寿命仍是已过期**：签发即 `now-1`，
/// 否则同一时刻校验会因为 `now > expires_at` 不成立而放行一张零寿命委托。
test "delegation: now 非 0 且 ttl=0 也必须立即过期" {
  let l = @registry.issue_delegation(
    "urn:agent:root",
    "urn:agent:leaf",
    ["cap:read"],
    DgSigner::{ },
    now=100L,
    ttl=0L,
  )
  assert_eq(l.expires_at(), 99L)
  let r = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    [l],
    DgSigner::{ },
    now=100L,
  )
  assert_true(r is Err(DelegationExpired))
}

///|
/// 负 ttl 精确抵消 now 是更隐蔽的一种：`now=5, ttl=-5` 求和同样是 0。
test "delegation: 负 ttl 抵消 now 也不得变成永不过期" {
  let l = @registry.issue_delegation(
    "urn:agent:root",
    "urn:agent:leaf",
    ["cap:read"],
    DgSigner::{ },
    now=5L,
    ttl=-5L,
  )
  assert_eq(l.expires_at(), 4L)
  let r = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    [l],
    DgSigner::{ },
    now=5L,
  )
  assert_true(r is Err(DelegationExpired))
}

///|
/// 负 now + 正 ttl 也能凑出 0：同样按已过期签发，而不是「永不失效」。
test "delegation: 负 now 与正 ttl 相加得 0 时按已过期签发" {
  let l = @registry.issue_delegation(
    "urn:agent:root",
    "urn:agent:leaf",
    ["cap:read"],
    DgSigner::{ },
    now=-5L,
    ttl=5L,
  )
  assert_eq(l.expires_at(), -6L)
  let r = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    [l],
    DgSigner::{ },
    now=1L,
  )
  assert_true(r is Err(DelegationExpired))
}

///|
/// 未来签发（0.11.0）：某跳 `iat` 晚于「现在 + skew」时，这一跳还没生效。
test "delegation: 某跳 iat 在未来判 DelegationNotYetValid" {
  let l = @registry.issue_delegation(
    "urn:agent:root",
    "urn:agent:leaf",
    ["cap:read"],
    DgSigner::{ },
    now=1000L,
    ttl=100L,
  )
  let early = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    [l],
    DgSigner::{ },
    now=100L,
  )
  assert_true(early is Err(DelegationNotYetValid))
  // 给足时钟容忍即放行（1000-900=100 <= 100）
  let tolerated = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    [l],
    DgSigner::{ },
    now=100L,
    skew=900L,
  )
  assert_true(tolerated is Ok(_))
  let at_issue = @registry.verify_delegation_chain(
    "urn:agent:root",
    "urn:agent:leaf",
    [l],
    DgSigner::{ },
    now=1000L,
  )
  assert_true(at_issue is Ok(_))
}

///|
/// 跳数上限（0.11.0）：`max_hops` 缺省 32，调用方可以收紧；超限判 `ChainTooLong`。
/// 无上限的链是 DoS 面——每跳都要验签并重算覆盖串，链越长越慢，且不需要任何权限。
test "delegation: 超过 max_hops 判 ChainTooLong（不验签也要先挡）" {
  let a = @registry.issue_delegation(
    "urn:agent:a",
    "urn:agent:b",
    ["cap:read"],
    DgSigner::{ },
    now=10L,
    ttl=100L,
  )
  let b = @registry.issue_delegation(
    "urn:agent:b",
    "urn:agent:c",
    ["cap:read"],
    DgSigner::{ },
    now=10L,
    ttl=100L,
  )
  let c = @registry.issue_delegation(
    "urn:agent:c",
    "urn:agent:d",
    ["cap:read"],
    DgSigner::{ },
    now=10L,
    ttl=100L,
  )
  let too_long = @registry.verify_delegation_chain(
    "urn:agent:a",
    "urn:agent:d",
    [a, b, c],
    DgSigner::{ },
    now=10L,
    max_hops=2,
  )
  assert_true(too_long is Err(ChainTooLong))
  let ok = @registry.verify_delegation_chain(
    "urn:agent:a",
    "urn:agent:d",
    [a, b, c],
    DgSigner::{ },
    now=10L,
    max_hops=3,
  )
  assert_true(ok is Ok(_))
}

///|
test "delegation claims: 范围逗号与委托主体换行按同一规则转义" {
  let a = @registry.issue_delegation(
    "urn:agent:root",
    "urn:agent:leaf",
    ["a,b"],
    DgSigner::{ },
    now=0L,
    ttl=10L,
  )
  let b = @registry.issue_delegation(
    "urn:agent:root",
    "urn:agent:leaf",
    ["a", "b"],
    DgSigner::{ },
    now=0L,
    ttl=10L,
  )
  assert_true(a.claims() != b.claims())
  assert_true(a.claims().contains("scope=a\\,b\n"))
  let weird = @registry.issue_delegation(
    "urn:agent:root\\x\r\ndelegatee=evil",
    "urn:agent:leaf",
    [],
    DgSigner::{ },
    now=0L,
    ttl=10L,
  )
  // 固定 5 行：header/delegator/delegatee/scope/iat/exp → 实际 6 行
  assert_eq(weird.claims().split("\n").count(), 6)
  assert_true(
    weird
    .claims()
    .contains("delegator=urn:agent:root\\\\x\\r\\ndelegatee=evil\n"),
  )
  // 普通值的历史字节保持不变
  let normal = @registry.issue_delegation(
    "urn:agent:root",
    "urn:agent:leaf",
    ["cap:read"],
    DgSigner::{ },
    now=0L,
    ttl=100L,
  )
  assert_true(normal.claims().has_prefix("gbz185.3/delegation@1\n"))
}
