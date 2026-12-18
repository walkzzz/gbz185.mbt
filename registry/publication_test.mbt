// GB/Z 185.4 §7 描述发布 / §8 描述变更 的黑盒用例。
// 黑盒：只经 pub API 走，不碰 priv 字段；注入桩（digest / gate）与生产实现同签名。

///|
fn[T] die(msg : String) -> T {
  println(msg)
  panic()
}

///|
struct FxDigest {}

///|
impl @registry.EventDigest for FxDigest with fn digest(_self, s) {
  "d" + s.length().to_string()
}

///|
struct FxDigest2 {}

///|
impl @registry.EventDigest for FxDigest2 with fn digest(_self, s) {
  "e" + s.length().to_string()
}

///|
struct AdmitAll {}

///|
impl @registry.PublisherGate for AdmitAll with fn admit(_self, _urn, _publisher) {
  Ok(())
}

///|
struct DenyInactive {}

///|
impl @registry.PublisherGate for DenyInactive with fn admit(
  _self,
  urn,
  _publisher,
) {
  Err(IdentityNotActive(urn))
}

///|
struct DenyAuth {}

///|
impl @registry.PublisherGate for DenyAuth with fn admit(_self, urn, publisher) {
  Err(NotAuthorized(publisher, urn))
}

///|
fn pid(urn : String, version : String) -> @capability.AgentDescription {
  {
    agent_id: urn,
    name: "desk",
    alias_name: None,
    version,
    description: "a desk agent",
    icon_address: None,
    provider: "acme",
    access_address: None,
    access_method: [],
    serving_area: None,
    authentication: None,
    capabilities: ["cap:read"],
    default_input_types: ["text/plain"],
    default_output_types: ["text/plain"],
    skills: [
      {
        skill_id: "s1",
        skill_name: "read",
        skill_description: "reads",
        tags: [],
        examples: [],
        input_types: ["text/plain"],
        output_types: ["text/plain"],
        dependencies: [],
      },
    ],
  }
}

///|
fn pub_live(
  p : @registry.DescriptionPublisher,
  d : &@registry.EventDigest,
) -> Unit {
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="urn:agent:ops",
    now=0L,
    effective_at=0L,
  )
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=0L)
  let _ = p.publish(d, urn~, version="1", now=0L)
  let _ = p.activate(d, urn~, now=0L)
}

///|
test "publication: submit 进入 Submitted 并记录摘要" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  match
    p.submit(
      d,
      desc=pid(urn, "1"),
      publisher="urn:agent:ops",
      now=10L,
      effective_at=20L,
    ) {
    Ok(_) => ()
    Err(_) => die("submit 应通过")
  }
  let got = p.entry(urn).unwrap()
  assert_eq(got.state, Submitted)
  assert_eq(got.version, "1")
  assert_eq(got.submitted_at, 10L)
  assert_eq(got.effective_at, 20L)
  // 摘要必须等于「注入算法作用于规范串」，不是随手取的一个常量
  let want = ("d" : String) +
    @capability.canonical_description_text(pid(urn, "1")).length().to_string()
  assert_eq(got.digest, want)
  assert_true(p.live(urn) is None)
}

///|
test "publication: 空属性被拒（表 1 必需项）" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let mut bad = pid("urn:agent:x", "1")
  bad = { ..bad, provider: "   ", }
  match
    p.submit(d, desc=bad, publisher="urn:agent:ops", now=0L, effective_at=0L) {
    Err(DescriptionIncomplete(f)) => assert_eq(f, "provider")
    _ => die("应报 DescriptionIncomplete(provider)")
  }
  assert_true(p.entry("urn:agent:x") is None)
}

///|
test "publication: 生效时刻早于受理时刻被拒" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  match
    p.submit(
      d,
      desc=pid("urn:agent:x", "1"),
      publisher="ops",
      now=100L,
      effective_at=99L,
    ) {
    Err(InvalidEffectiveTime(eff, now)) => {
      assert_eq(eff, 99L)
      assert_eq(now, 100L)
    }
    _ => die("应报 InvalidEffectiveTime")
  }
}

///|
test "publication: 在途版本只能有一个" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let _ = p.submit(
    d,
    desc=pid("urn:agent:x", "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  match
    p.submit(
      d,
      desc=pid("urn:agent:x", "1"),
      publisher="ops",
      now=0L,
      effective_at=0L,
    ) {
    Err(DuplicateVersion(urn, v)) => {
      assert_eq(urn, "urn:agent:x")
      assert_eq(v, "1")
    }
    _ => die("同版本重复提交应报 DuplicateVersion")
  }
  match
    p.submit(
      d,
      desc=pid("urn:agent:x", "2"),
      publisher="ops",
      now=0L,
      effective_at=0L,
    ) {
    Err(DuplicateVersion(_, v)) => assert_eq(v, "1")
    _ => die("在途期间提交新版本应报 DuplicateVersion(在途版本)")
  }
}

///|
test "publication: verify 通过进入 Checked，拒绝进入 Rejected 并留痕" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  match p.verify(d, AdmitAll::{ }, urn~, version="1", now=1L) {
    Ok(_) => ()
    Err(_) => die("verify 应通过")
  }
  assert_eq(p.entry(urn).unwrap().state, Checked)

  let q = @registry.DescriptionPublisher::new()
  let _ = q.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  match q.verify(d, DenyInactive::{ }, urn~, version="1", now=1L) {
    Err(IdentityNotActive(u)) => assert_eq(u, urn)
    _ => die("应报 IdentityNotActive")
  }
  assert_eq(q.entry(urn).unwrap().state, Rejected)
  // 拒绝也要落链：submit + reject 两条
  assert_eq(q.audit_entries().length(), 2)
  match q.verify(d, AdmitAll::{ }, urn~, version="1", now=2L) {
    Err(InvalidTransition(Rejected, _)) => ()
    _ => die("Rejected 不可再 verify")
  }
}

///|
test "publication: 权限拒绝携带双方身份" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="urn:agent:mallory",
    now=0L,
    effective_at=0L,
  )
  match p.verify(d, DenyAuth::{ }, urn~, version="1", now=1L) {
    Err(NotAuthorized(publisher, u)) => {
      assert_eq(publisher, "urn:agent:mallory")
      assert_eq(u, urn)
    }
    _ => die("应报 NotAuthorized")
  }
}

///|
test "publication: verify 的未知 urn / 版本不符分别报错" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  match p.verify(d, AdmitAll::{ }, urn="urn:agent:ghost", version="1", now=0L) {
    Err(UnknownPublication(u)) => assert_eq(u, "urn:agent:ghost")
    _ => die("应报 UnknownPublication")
  }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "2"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  match p.verify(d, AdmitAll::{ }, urn~, version="1", now=0L) {
    Err(VersionMismatch(u, v)) => {
      assert_eq(u, urn)
      assert_eq(v, "2")
    }
    _ => die("应报 VersionMismatch(在途版本)")
  }
}

///|
test "publication: 未经核验不能发布；发布产出回执" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=10L,
    effective_at=50L,
  )
  match p.publish(d, urn~, version="1", now=20L) {
    Err(InvalidTransition(Submitted, _)) => ()
    _ => die("Submitted 不可 publish")
  }
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=15L)
  let receipt = match p.publish(d, urn~, version="1", now=20L) {
    Ok(r) => r
    Err(_) => die("publish 应通过")
  }
  assert_eq(receipt.urn, urn)
  assert_eq(receipt.version, "1")
  assert_eq(receipt.issuer, "urn:agent:publisher")
  assert_eq(receipt.publisher, "ops")
  assert_eq(receipt.published_at, 20L)
  assert_eq(receipt.effective_at, 50L)
  // submit/verify 两条之后才是 publish，所以审计位次必须是 2
  assert_eq(receipt.audit_seq, 2)
  assert_eq(receipt.digest, p.entry(urn).unwrap().digest)
  assert_eq(p.receipt_count(), 1)
  assert_eq(p.entry(urn).unwrap().state, Published)
  // Published 还没到生效时刻，对外仍不可见
  assert_true(p.live(urn) is None)
}

///|
test "publication: 未到生效时刻不能上线，到点即 Live" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=100L,
  )
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=0L)
  let _ = p.publish(d, urn~, version="1", now=0L)
  match p.activate(d, urn~, now=99L) {
    Err(NotYetEffective(eff)) => assert_eq(eff, 100L)
    _ => die("应报 NotYetEffective(100)")
  }
  assert_true(p.live(urn) is None)
  let _ = p.activate(d, urn~, now=100L)
  let live = p.live(urn).unwrap()
  assert_eq(live.version, "1")
  assert_eq(live.state, Live)
}

///|
test "publication: 未发布不能直接上线" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  match p.activate(d, urn~, now=0L) {
    Err(InvalidTransition(Submitted, _)) => ()
    _ => die("Submitted 不可 activate")
  }
}

///|
test "publication: 新版本上线后旧版本退位，且在途期间旧版仍可见" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  assert_eq(p.live(urn).unwrap().version, "1")

  let _ = p.submit(
    d,
    desc=pid(urn, "2"),
    publisher="ops",
    now=10L,
    effective_at=20L,
  )
  // 灰度期：新版本在途，对外仍是 v1
  assert_eq(p.live(urn).unwrap().version, "1")
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="2", now=11L)
  let _ = p.publish(d, urn~, version="2", now=12L)
  let _ = p.activate(d, urn~, now=20L)
  assert_eq(p.live(urn).unwrap().version, "2")
  // 退位必须留痕：链里要有一条 supersede（正文里带旧版本号）
  let events = p.audit_entries()
  let mut superseded = 0
  for e in events {
    if e.body.contains("supersede") {
      superseded = superseded + 1
    }
  }
  assert_eq(superseded, 1)
}

///|
test "publication: 与已上线版本同版本号被拒" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  pub_live(p, d)
  match
    p.submit(
      d,
      desc=pid("urn:agent:x", "1"),
      publisher="ops",
      now=30L,
      effective_at=30L,
    ) {
    Err(SameAsLiveVersion(_, v)) => assert_eq(v, "1")
    _ => die("应报 SameAsLiveVersion")
  }
}

///|
test "publication: 撤回立刻不可发现，且必须给理由" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  match p.withdraw(d, urn~, now=1L, reason="   ") {
    Err(ReasonRequired) => ()
    _ => die("空白理由应报 ReasonRequired")
  }
  assert_eq(p.live(urn).unwrap().version, "1")
  let _ = p.withdraw(d, urn~, now=2L, reason="provider下线")
  assert_true(p.live(urn) is None)
  assert_eq(p.entry(urn).unwrap().state, Withdrawn)
  match p.withdraw(d, urn~, now=3L, reason="再撤一次") {
    Err(InvalidTransition(Withdrawn, _)) => ()
    _ => die("Withdrawn 不可再撤")
  }
}

///|
test "publication: 摘要随注入算法变化（证明摘要不是写死的）" {
  let a = @registry.DescriptionPublisher::new()
  let b = @registry.DescriptionPublisher::new()
  let urn = "urn:agent:x"
  let _ = a.submit(
    FxDigest::{ },
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  let _ = b.submit(
    FxDigest2::{ },
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  assert_true(a.entry(urn).unwrap().digest != b.entry(urn).unwrap().digest)
}

///|
test "publication: 空 issuer 不允许上线" {
  let p = @registry.DescriptionPublisher::new(issuer="")
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=0L)
  let _ = p.publish(d, urn~, version="1", now=0L)
  match p.activate(d, urn~, now=0L) {
    Err(IdentityNotActive(u)) => assert_eq(u, urn)
    _ => die("空 issuer 上线应被拒")
  }
}

///|
test "publication: 审计链整链可复算" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  pub_live(p, d)
  assert_true(p.audit_intact(d))
  assert_true(p.audit_head() != "")
  assert_eq(p.audit_entries().length(), 4)
}

///|
test "publication: Publication JSON 往返" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=5L,
    effective_at=9L,
  )
  let before = p.entry(urn).unwrap()
  let after = @registry.Publication::from_json(before.to_json())
  assert_eq(after, before)
  assert_eq(after.state, Submitted)
  assert_true(after.published_at is None)
}

///|
test "publication: Publication JSON 非法 state 报 BadValue" {
  let j : Json = {
    "urn": "urn:agent:x",
    "version": "1",
    "digest": "d",
    "publisher": "ops",
    "state": "zombie",
    "submittedAt": 0,
    "effectiveAt": 0,
    "publishedAt": null,
    "receiptSeq": 0,
  }
  let mut raised = false
  try {
    let _ = @registry.Publication::from_json(j)
  } catch {
    BadValue(f, v) => {
      raised = true
      assert_eq(f, "state")
      assert_eq(v, "zombie")
    }
    _ => ()
  }
  assert_true(raised)
}

///|
test "publication: 变更申请 → 审核 → 回应" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  match
    p.request_change(
      d,
      urn="urn:agent:ghost",
      kind=Modify,
      summary="x",
      requester="ops",
      now=1L,
    ) {
    Err(UnknownPublication(u)) => assert_eq(u, "urn:agent:ghost")
    _ => die("应报 UnknownPublication")
  }
  match
    p.request_change(
      d,
      urn~,
      kind=Modify,
      summary="  ",
      requester="ops",
      now=1L,
    ) {
    Err(ReasonRequired) => ()
    _ => die("空白理由应被拒")
  }
  let id = match
    p.request_change(
      d,
      urn~,
      kind=Modify,
      summary="改缺省输入类型",
      requester="ops",
      now=1L,
    ) {
    Ok(id) => id
    Err(_) => die("申请应通过")
  }
  assert_eq(id, "chg:0")
  assert_eq(p.change(id).unwrap().state, Requested)
  assert_eq(p.change(id).unwrap().base_version, "1")
  match p.apply_change(d, id~, now=2L) {
    Err(ChangeNotApproved(_)) => ()
    _ => die("未批准不能回应")
  }
  match p.decide_change(d, id~, approve=false, now=3L) {
    Err(ReasonRequired) => ()
    _ => die("拒绝必须给理由")
  }
  let _ = p.decide_change(d, id~, approve=true, now=4L)
  assert_eq(p.change(id).unwrap().state, Approved)
  match p.decide_change(d, id~, approve=true, now=5L) {
    Err(AlreadyDecided(_)) => ()
    _ => die("重复决策应被拒")
  }
  let _ = p.apply_change(d, id~, now=6L)
  assert_eq(p.change(id).unwrap().state, Applied)
  assert_eq(p.changes().length(), 1)
}

///|
test "publication: 撤回型变更会真正撤回描述" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  let id = match
    p.request_change(
      d,
      urn~,
      kind=Withdraw,
      summary="合规要求下线",
      requester="ops",
      now=1L,
    ) {
    Ok(id) => id
    Err(_) => die("申请应通过")
  }
  let _ = p.decide_change(d, id~, approve=true, now=2L)
  let _ = p.apply_change(d, id~, now=3L)
  assert_eq(p.change(id).unwrap().state, Applied)
  assert_true(p.live(urn) is None)
  assert_eq(p.entry(urn).unwrap().state, Withdrawn)
}

///|
test "publication: 撤回型变更在描述已撤回时失败且状态停在 Approved" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  let _ = p.withdraw(d, urn~, now=1L, reason="先手工撤")
  let id = match
    p.request_change(
      d,
      urn~,
      kind=Withdraw,
      summary="再撤一次",
      requester="ops",
      now=2L,
    ) {
    Ok(id) => id
    Err(_) => die("申请应通过")
  }
  let _ = p.decide_change(d, id~, approve=true, now=3L)
  match p.apply_change(d, id~, now=4L) {
    Err(InvalidTransition(Withdrawn, _)) => ()
    _ => die("应报 InvalidTransition(Withdrawn)")
  }
  assert_eq(p.change(id).unwrap().state, Approved)
}

///|
test "publication: ChangeRequest JSON 往返" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  let id = p
    .request_change(
      d,
      urn~,
      kind=Republish,
      summary="换发布点",
      requester="ops",
      now=1L,
    )
    .unwrap()
  let before = p.change(id).unwrap()
  let after = @registry.ChangeRequest::from_json(before.to_json())
  assert_eq(after, before)
  assert_eq(after.kind, Republish)
  assert_true(after.decided_at is None)
}

///|
test "publication: 拒绝原因带国标错误码" {
  let cases : Array[(@registry.PublishRejection, String)] = [
    (IdentityNotActive("u"), "DESC-7001"),
    (NotAuthorized("p", "u"), "DESC-7002"),
    (DescriptionIncomplete("name"), "DESC-7003"),
    (DuplicateVersion("u", "1"), "DESC-7004"),
    (SameAsLiveVersion("u", "1"), "DESC-7005"),
    (InvalidEffectiveTime(1L, 2L), "DESC-7006"),
    (VersionMismatch("u", "1"), "DESC-7007"),
    (UnknownPublication("u"), "DESC-7008"),
    (UnknownChange("c"), "DESC-7009"),
    (InvalidTransition(Submitted, Verify), "DESC-7010"),
    (NotYetEffective(1L), "DESC-7011"),
    (ReasonRequired, "DESC-7012"),
    (ChangeNotApproved("c"), "DESC-7013"),
    (AlreadyDecided("c"), "DESC-7014"),
  ]
  for pair in cases {
    let (e, code) = pair
    assert_eq(@wire.ProtocolError::code(e), code)
    assert_eq(@wire.ProtocolError::part(e), "gbz185.4")
  }
}

///|
test "publication: 描述规范串拒绝分隔符歧义" {
  let a = pid("urn:agent:ab", "1")
  let b = { ..a, capabilities: ["cap:read|x"], }
  let c = { ..a, capabilities: ["cap:read", "x"], }
  let ta = @capability.canonical_description_text(a)
  let tb = @capability.canonical_description_text(b)
  let tc = @capability.canonical_description_text(c)
  assert_true(tb != tc)
  // 同内容重复计算必须逐字相同（摘要稳定性的前提）
  assert_eq(ta, @capability.canonical_description_text(a))
}

///|
test "publication: 描述规范串对声明顺序敏感" {
  let a = pid("urn:agent:x", "1")
  let b = { ..a, capabilities: ["cap:write", "cap:read"], }
  assert_true(
    @capability.canonical_description_text(a) !=
    @capability.canonical_description_text(b),
  )
}

///|
test "publication: 每条拒绝原因都能渲染成人读文本" {
  let cases : Array[@registry.PublishRejection] = [
    IdentityNotActive("urn:agent:x"),
    NotAuthorized("p", "urn:agent:x"),
    DescriptionIncomplete("name"),
    DuplicateVersion("urn:agent:x", "1"),
    SameAsLiveVersion("urn:agent:x", "1"),
    InvalidEffectiveTime(1L, 2L),
    VersionMismatch("urn:agent:x", "1"),
    UnknownPublication("urn:agent:x"),
    UnknownChange("chg:9"),
    InvalidTransition(Submitted, Verify),
    NotYetEffective(5L),
    ReasonRequired,
    ChangeNotApproved("chg:1"),
    AlreadyDecided("chg:1"),
  ]
  for e in cases {
    let text = e.to_string()
    assert_true(text.length() > 0)
    // message() 走同一条渲染，两处不能各写一套
    assert_eq(@wire.ProtocolError::message(e), text)
  }
}

///|
test "publication: 回执 JSON 往返" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=1L,
    effective_at=4L,
  )
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=2L)
  let r = p.publish(d, urn~, version="1", now=3L).unwrap()
  let back = @registry.PublishReceipt::from_json(r.to_json())
  assert_eq(back, r)
  assert_eq(back.published_at, 3L)
  assert_eq(back.effective_at, 4L)
  assert_eq(back.audit_seq, 2)
}

///|
test "publication: 各状态都能从 JSON 读回（state 文本双向一致）" {
  let texts : Array[String] = [
    "submitted", "checked", "published", "live", "superseded", "withdrawn", "rejected",
  ]
  for t in texts {
    let j : Json = {
      "urn": "urn:agent:x",
      "version": "1",
      "digest": "d",
      "publisher": "ops",
      "state": t,
      "submittedAt": 0,
      "effectiveAt": 0,
      "publishedAt": 1,
      "receiptSeq": 0,
    }
    let back = @registry.Publication::from_json(j)
    assert_eq(back.to_json().stringify(), j.stringify())
  }
}

///|
test "publication: 变更单的 kind/state 文本双向一致，非法值报 BadValue" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  let id = p
    .request_change(
      d,
      urn~,
      kind=Withdraw,
      summary="下线",
      requester="ops",
      now=1L,
    )
    .unwrap()
  let _ = p.decide_change(d, id~, approve=true, now=2L)
  let before = p.change(id).unwrap()
  let after = @registry.ChangeRequest::from_json(before.to_json())
  assert_eq(after, before)
  assert_eq(after.decided_at, Some(2L))
  let mut raised = 0
  for bad in ["kind", "changeState"] {
    let kind_text = if bad == "kind" { "rename" } else { "withdraw" }
    let state_text = if bad == "kind" { "approved" } else { "zombie" }
    let mutated : Json = {
      "id": "chg:0",
      "urn": urn,
      "baseVersion": "1",
      "kind": kind_text,
      "summary": "下线",
      "requester": "ops",
      "submittedAt": 1,
      "state": state_text,
      "decidedAt": 2,
      "decisionReason": "",
    }
    try {
      let _ = @registry.ChangeRequest::from_json(mutated)
    } catch {
      BadValue(_, _) => raised = raised + 1
      _ => ()
    }
  }
  assert_eq(raised, 2)
}

///|
test "publication: 撤回后同版本不能直接复用" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  let _ = p.withdraw(d, urn~, now=1L, reason="下线")
  // 同版本重新提交要被拒：撤回的版本不复用，避免「同一版本号出现两份不同摘要」
  match
    p.submit(d, desc=pid(urn, "1"), publisher="ops", now=2L, effective_at=2L) {
    Err(DuplicateVersion(_, v)) => assert_eq(v, "1")
    _ => die("撤回后复用同版本应被拒")
  }
  // 换版本号可以重新发布
  let _ = p.submit(
    d,
    desc=pid(urn, "2"),
    publisher="ops",
    now=3L,
    effective_at=3L,
  )
  assert_eq(p.entry(urn).unwrap().version, "2")
}

///|
test "publication: 未知 urn / 未知变更单在 publish/activate/withdraw/decide/apply 上都报错" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let ghost = "urn:agent:ghost"
  match p.publish(d, urn=ghost, version="1", now=0L) {
    Err(UnknownPublication(_)) => ()
    _ => die("publish 未知 urn 应报 UnknownPublication")
  }
  match p.activate(d, urn=ghost, now=0L) {
    Err(UnknownPublication(_)) => ()
    _ => die("activate 未知 urn 应报 UnknownPublication")
  }
  match p.withdraw(d, urn=ghost, now=0L, reason="x") {
    Err(UnknownPublication(_)) => ()
    _ => die("withdraw 未知 urn 应报 UnknownPublication")
  }
  match p.decide_change(d, id="chg:404", approve=true, now=0L) {
    Err(UnknownChange(_)) => ()
    _ => die("decide 未知变更单应报 UnknownChange")
  }
  match p.apply_change(d, id="chg:404", now=0L) {
    Err(UnknownChange(_)) => ()
    _ => die("apply 未知变更单应报 UnknownChange")
  }
}

///|
test "publication: issuer 访问器与默认发布方" {
  let p = @registry.DescriptionPublisher::new()
  assert_eq(p.issuer(), "urn:agent:publisher")
  let q = @registry.DescriptionPublisher::new(issuer="urn:agent:authority")
  assert_eq(q.issuer(), "urn:agent:authority")
}

///|
test "publication: Modify 类变更与 Rejected/Applied 状态的文本双向一致" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  let id1 = p
    .request_change(
      d,
      urn~,
      kind=Modify,
      summary="改描述",
      requester="ops",
      now=1L,
    )
    .unwrap()
  let modify_back = @registry.ChangeRequest::from_json(
    p.change(id1).unwrap().to_json(),
  )
  assert_eq(modify_back.kind, Modify)
  let _ = p.decide_change(d, id=id1, approve=false, now=2L, reason="缺证据")
  let rejected = p.change(id1).unwrap()
  assert_eq(rejected.state, Rejected)
  let rejected_back = @registry.ChangeRequest::from_json(rejected.to_json())
  assert_eq(rejected_back.state, Rejected)
  let id2 = p
    .request_change(
      d,
      urn~,
      kind=Republish,
      summary="换发布点",
      requester="ops",
      now=3L,
    )
    .unwrap()
  let _ = p.decide_change(d, id=id2, approve=true, now=4L)
  let _ = p.apply_change(d, id=id2, now=5L)
  let applied_back = @registry.ChangeRequest::from_json(
    p.change(id2).unwrap().to_json(),
  )
  assert_eq(applied_back.state, Applied)
}

///|
test "publication: publish 携带错误版本被拒" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "3"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="3", now=0L)
  match p.publish(d, urn~, version="2", now=1L) {
    Err(VersionMismatch(_, v)) => assert_eq(v, "3")
    _ => die("publish 版本不符应报 VersionMismatch")
  }
}
