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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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

  let q = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let a = @registry.DescriptionPublisher::new(require_warrant=false)
  let b = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(issuer="", require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
  let d = FxDigest::{ }
  pub_live(p, d)
  assert_true(p.audit_intact(d))
  assert_true(p.audit_head() != "")
  assert_eq(p.audit_entries().length(), 4)
}

///|
test "publication: Publication JSON 往返" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
      registered_info="desc@1",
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
      registered_info="desc@1",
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
      registered_info="desc@1",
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
  // §8 d)：批准不等于生效——新版本还没上线，回应必须停在 Approved。
  match p.apply_change(d, id~, now=6L) {
    Err(ChangeNotEffective(ghost)) => assert_eq(ghost, id)
    _ => die("新版未上线时不应算生效")
  }
  assert_eq(p.change(id).unwrap().state, Approved)
  // 走完新版本的上线流程后，同一张变更单才收尾。
  let _ = p.submit(
    d,
    desc=pid(urn, "2"),
    publisher="ops",
    now=7L,
    effective_at=7L,
  )
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="2", now=7L)
  let _ = p.publish(d, urn~, version="2", now=7L)
  let _ = p.activate(d, urn~, now=7L)
  let _ = p.apply_change(d, id~, now=8L)
  assert_eq(p.change(id).unwrap().state, Applied)
  assert_eq(p.changes().length(), 1)
  // 变更清单是快照：外部清空/追加不能改动发布者内部状态
  let leaked_changes = p.changes()
  leaked_changes.clear()
  assert_eq(p.changes().length(), 1)
}

///|
test "publication: 撤回型变更会真正撤回描述" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
      registered_info="desc@1",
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
      registered_info="desc@1",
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
      registered_info="desc@1",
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
    (RegistrationInfoRequired, "DESC-7015"),
    (WarrantRequired, "DESC-7016"),
    (WarrantMismatch("a", "b"), "DESC-7017"),
    (WarrantIssuerMismatch("a", "b"), "DESC-7018"),
    (ChangeNotEffective("c"), "DESC-7019"),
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
      "publishRequest": null,
      "warrant": null,
    }
    let back = @registry.Publication::from_json(j)
    assert_eq(back.to_json().stringify(), j.stringify())
  }
}

///|
test "publication: 变更单的 kind/state 文本双向一致，非法值报 BadValue" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
      registered_info="desc@1",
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
  assert_eq(p.issuer(), "urn:agent:publisher")
  let q = @registry.DescriptionPublisher::new(
    issuer="urn:agent:authority",
    require_warrant=false,
  )
  assert_eq(q.issuer(), "urn:agent:authority")
}

///|
test "publication: Modify 类变更与 Rejected/Applied 状态的文本双向一致" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
      registered_info="desc@1",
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
      registered_info="desc@1",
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
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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

///|
test "publication: §7 a) 默认要求发布证书，缺证不得发布" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  assert_true(p.warrant_required())
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=0L)
  match p.publish(d, urn~, version="1", now=1L) {
    Err(WarrantRequired) => ()
    _ => die("缺证书应被拒")
  }
  // 被拒之后仍在 Checked：证书缺失属于「还没准备好」，不是终局拒绝
  assert_eq(p.entry(urn).unwrap().state, Checked)
}

///|
test "publication: §7 a) 证书签发后发布成功并随记录存证" {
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
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=0L)
  let w = match
    p.request_warrant(
      d,
      urn~,
      version="1",
      publisher="ops",
      now=1L,
      key_digest="sha256:abc",
    ) {
    Ok(w) => w
    Err(_) => die("签发应通过")
  }
  assert_eq(w.issuer, "urn:agent:publisher")
  assert_eq(w.registered_digest, p.entry(urn).unwrap().digest)
  assert_eq(w.key_digest, "sha256:abc")
  let receipt = match p.publish(d, urn~, version="1", now=2L, warrant=Some(w)) {
    Ok(r) => r
    Err(_) => die("持证发布应通过")
  }
  assert_eq(receipt.digest, w.registered_digest)
  assert_eq(p.warrant_of(urn, "1").unwrap(), w)
  let _ = p.activate(d, urn~, now=2L)
  assert_eq(p.live(urn).unwrap().warrant.unwrap(), w)
}

///|
test "publication: §7 b) 证书摘要与在途描述不符即拒绝" {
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
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=0L)
  // 伪造一张「注册信息摘要对不上」的证书：描述在注册后被替换过就得挡住
  let forged : @registry.PublishWarrant = {
    urn,
    version: "1",
    registered_digest: "d-forged",
    publisher: "ops",
    issuer: "urn:agent:publisher",
    issued_at: 1L,
    key_digest: "",
  }
  match p.publish(d, urn~, version="1", now=2L, warrant=Some(forged)) {
    Err(WarrantMismatch(expected, actual)) => {
      assert_eq(expected, p.entry(urn).unwrap().digest)
      assert_eq(actual, "d-forged")
    }
    _ => die("摘要不符应报 WarrantMismatch")
  }
}

///|
test "publication: §7 a) 证书签发方必须是本管理方" {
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
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=0L)
  let w = p
    .request_warrant(d, urn~, version="1", publisher="ops", now=1L)
    .unwrap()
  let foreign = { ..w, issuer: "urn:agent:other", }
  match p.publish(d, urn~, version="1", now=2L, warrant=Some(foreign)) {
    Err(WarrantIssuerMismatch(expected, actual)) => {
      assert_eq(expected, "urn:agent:publisher")
      assert_eq(actual, "urn:agent:other")
    }
    _ => die("签发方不符应报 WarrantIssuerMismatch")
  }
  // 证书指向别的版本同样拦下
  match
    p.publish(
      d,
      urn~,
      version="1",
      now=2L,
      warrant=Some({ ..w, version: "9", }),
    ) {
    Err(WarrantMismatch(_, _)) => ()
    _ => die("版本不符应报 WarrantMismatch")
  }
  // 证书的发布者与在途发布者不一致同样拦下
  match
    p.publish(
      d,
      urn~,
      version="1",
      now=2L,
      warrant=Some({ ..w, publisher: "eve", }),
    ) {
    Err(NotAuthorized(_, _)) => ()
    _ => die("发布者不符应报 NotAuthorized")
  }
}

///|
test "publication: §7 a) 证书只能对在途版本签发" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  match
    p.request_warrant(
      d,
      urn="urn:agent:ghost",
      version="1",
      publisher="ops",
      now=0L,
    ) {
    Err(UnknownPublication(u)) => assert_eq(u, "urn:agent:ghost")
    _ => die("未知 urn 应报 UnknownPublication")
  }
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=0L)
  let w = p
    .request_warrant(d, urn~, version="1", publisher="ops", now=1L)
    .unwrap()
  let _ = p.publish(d, urn~, version="1", now=2L, warrant=Some(w))
  match p.request_warrant(d, urn~, version="1", publisher="ops", now=3L) {
    Err(InvalidTransition(Published, Warrant)) => ()
    _ => die("已发布后不得再签发证书")
  }
}

///|
test "publication: §7 提供方自行发布路径可关闭证书要求" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  assert_true(!p.warrant_required())
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=0L)
  let receipt = match p.publish(d, urn~, version="1", now=1L) {
    Ok(r) => r
    Err(_) => die("自行发布路径应放行")
  }
  assert_eq(receipt.urn, urn)
  assert_true(p.entry(urn).unwrap().warrant is None)
}

///|
test "publication: §7 c) 发布请求附加信息随记录存证并可往返" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let req = @registry.PublishRequest::new(
    regions=["CN", "SG"],
    open_beta=true,
    paid=false,
    permissions=["scope:cap:read"],
    copyright="CR-2026-0001",
    extra=["contact=ops@example.com"],
  )
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
    request=Some(req),
  )
  let stored = p.entry(urn).unwrap().request.unwrap()
  assert_eq(stored, req)
  assert_eq(stored.regions.length(), 2)
  assert_eq(stored.copyright, "CR-2026-0001")
  let back = @registry.PublishRequest::from_json(req.to_json())
  assert_eq(back, req)
  // 记录整体往返也必须带着附加信息
  let whole = @registry.Publication::from_json(p.entry(urn).unwrap().to_json())
  assert_eq(whole, p.entry(urn).unwrap())
}

///|
test "publication: §8 a) 变更申请必须携带注册信息" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  match
    p.request_change(
      d,
      urn~,
      kind=Modify,
      summary="改描述",
      requester="ops",
      registered_info="   ",
      now=1L,
    ) {
    Err(RegistrationInfoRequired) => ()
    _ => die("缺注册信息应被拒")
  }
  assert_eq(p.changes().length(), 0)
}

///|
test "publication: §8 a) 变更申请携带的发布信息可读回" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  pub_live(p, d)
  let req = @registry.PublishRequest::new(regions=["CN"], paid=true)
  let id = p
    .request_change(
      d,
      urn~,
      kind=Modify,
      summary="改描述并重发",
      requester="ops",
      registered_info="desc@2",
      publish_request=Some(req),
      now=1L,
    )
    .unwrap()
  let got = p.change(id).unwrap()
  assert_eq(got.registered_info, "desc@2")
  assert_eq(got.publish_request.unwrap(), req)
  let back = @registry.ChangeRequest::from_json(got.to_json())
  assert_eq(back, got)
}

///|
test "publication: §8 d) Republish 需要原版本仍在线" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
      registered_info="desc@1",
      now=1L,
    )
    .unwrap()
  let _ = p.decide_change(d, id~, approve=true, now=2L)
  let _ = p.apply_change(d, id~, now=3L)
  assert_eq(p.change(id).unwrap().state, Applied)
  // 已下线之后再声称「换了发布点」不成立
  let _ = p.withdraw(d, urn~, now=4L, reason="下线")
  let id2 = p
    .request_change(
      d,
      urn~,
      kind=Republish,
      summary="再换一次",
      requester="ops",
      registered_info="desc@1",
      now=5L,
    )
    .unwrap()
  let _ = p.decide_change(d, id=id2, approve=true, now=6L)
  match p.apply_change(d, id=id2, now=7L) {
    Err(ChangeNotEffective(chg)) => assert_eq(chg, id2)
    _ => die("离线状态下的 Republish 不应算生效")
  }
}

///|
test "publication: §8 d) Republish 只认原版本仍在线（新版本上线后旧版本不可重发）" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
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
      registered_info="desc@1",
      now=1L,
    )
    .unwrap()
  let _ = p.decide_change(d, id~, approve=true, now=2L)
  // 新版本上线，v1 已让位：原版本不在线了
  let _ = p.submit(
    d,
    desc=pid(urn, "2"),
    publisher="urn:agent:ops",
    now=3L,
    effective_at=3L,
  )
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="2", now=3L)
  let _ = p.publish(d, urn~, version="2", now=4L)
  let _ = p.activate(d, urn~, now=4L)
  match p.apply_change(d, id~, now=5L) {
    Err(ChangeNotEffective(chg)) => assert_eq(chg, id)
    _ => die("原版本已不在线时的 Republish 不应算生效")
  }
  assert_eq(p.change(id).unwrap().state, Approved)
}

///|
test "publication: 证书签发事件进入同一条审计链" {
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
  let w = p
    .request_warrant(d, urn~, version="1", publisher="ops", now=1L)
    .unwrap()
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=1L)
  let _ = p.publish(d, urn~, version="1", now=2L, warrant=Some(w))
  let _ = p.activate(d, urn~, now=2L)
  let joined = StringBuilder()
  for e in p.audit_entries() {
    joined.write_string(e.body)
  }
  assert_true(joined.to_string().contains("warrant"))
  assert_true(p.audit_intact(d))
  // submit + warrant + verify + publish + activate：每一次迁移都留痕
  assert_eq(p.audit_entries().length(), 5)
}

///|
test "publication: 19 种拒绝原因的 message 与 code 都不为空" {
  let cases : Array[@registry.PublishRejection] = [
    IdentityNotActive("u"),
    NotAuthorized("p", "u"),
    DescriptionIncomplete("name"),
    DuplicateVersion("u", "1"),
    SameAsLiveVersion("u", "1"),
    InvalidEffectiveTime(1L, 2L),
    VersionMismatch("u", "1"),
    UnknownPublication("u"),
    UnknownChange("c"),
    InvalidTransition(Submitted, Verify),
    NotYetEffective(1L),
    ReasonRequired,
    ChangeNotApproved("c"),
    AlreadyDecided("c"),
    RegistrationInfoRequired,
    WarrantRequired,
    WarrantMismatch("a", "b"),
    WarrantIssuerMismatch("a", "b"),
    ChangeNotEffective("c"),
  ]
  for e in cases {
    assert_true(@wire.ProtocolError::message(e) != "")
    assert_true(@wire.ProtocolError::code(e).has_prefix("DESC-70"))
  }
}

///|
test "publication: 发布证书 JSON 往返" {
  let w : @registry.PublishWarrant = {
    urn: "urn:agent:x",
    version: "1",
    registered_digest: "d5",
    publisher: "ops",
    issuer: "urn:agent:publisher",
    issued_at: 7L,
    key_digest: "sha256:abc",
  }
  let back = @registry.PublishWarrant::from_json(w.to_json())
  assert_eq(back, w)
  assert_eq(back.issued_at, 7L)
  assert_eq(back.key_digest, "sha256:abc")
  // 空附加信息也必须能往返（§7 c) 是「可索取」，未索取就是全空）
  let empty = @registry.PublishRequest::new()
  let empty_back = @registry.PublishRequest::from_json(empty.to_json())
  assert_eq(empty_back, empty)
  assert_eq(empty_back.regions.length(), 0)
  assert_true(!empty_back.open_beta)
}

///|
test "publication: 证书随发布记录整体 JSON 往返" {
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
    request=Some(@registry.PublishRequest::new(regions=["CN"])),
  )
  let w = p
    .request_warrant(d, urn~, version="1", publisher="ops", now=1L)
    .unwrap()
  let _ = p.verify(d, AdmitAll::{ }, urn~, version="1", now=1L)
  let _ = p.publish(d, urn~, version="1", now=2L, warrant=Some(w))
  let live_entry = p.entry(urn).unwrap()
  let back = @registry.Publication::from_json(live_entry.to_json())
  assert_eq(back, live_entry)
  assert_eq(back.warrant.unwrap(), w)
  assert_eq(back.request.unwrap().regions, ["CN"])
}

///|
test "publication: 证书签发的三条拒绝路径" {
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
  // 版本不符
  match p.request_warrant(d, urn~, version="9", publisher="ops", now=1L) {
    Err(VersionMismatch(_, v)) => assert_eq(v, "1")
    _ => die("版本不符应报 VersionMismatch")
  }
  // 发布者不符
  match p.request_warrant(d, urn~, version="1", publisher="eve", now=1L) {
    Err(NotAuthorized(_, _)) => ()
    _ => die("发布者不符应报 NotAuthorized")
  }
  // 签发方为空
  let q = @registry.DescriptionPublisher::new(issuer="")
  let _ = q.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  match q.request_warrant(d, urn~, version="1", publisher="ops", now=1L) {
    Err(IdentityNotActive(u)) => assert_eq(u, urn)
    _ => die("空签发方应报 IdentityNotActive")
  }
}

///|
test "publication: 从未上线时 Modify 变更不算生效" {
  let p = @registry.DescriptionPublisher::new(require_warrant=false)
  let d = FxDigest::{ }
  let urn = "urn:agent:x"
  let _ = p.submit(
    d,
    desc=pid(urn, "1"),
    publisher="ops",
    now=0L,
    effective_at=0L,
  )
  let id = p
    .request_change(
      d,
      urn~,
      kind=Modify,
      summary="改描述",
      requester="ops",
      registered_info="desc@2",
      now=1L,
    )
    .unwrap()
  let _ = p.decide_change(d, id~, approve=true, now=2L)
  match p.apply_change(d, id~, now=3L) {
    Err(ChangeNotEffective(chg)) => assert_eq(chg, id)
    _ => die("无上线版本时不应算生效")
  }
}

///|
test "publication: 证书存储键按长度前缀区分，@ 拼接不再碰撞" {
  // 旧键 urn + "@" + version：("urn:a","b@v") 与 ("urn:a@b","v") 同为 "urn:a@b@v"
  let p = @registry.DescriptionPublisher::new()
  let d = FxDigest::{ }
  match
    p.submit(
      d,
      desc=pid("urn:a", "b@v"),
      publisher="ops",
      now=0L,
      effective_at=0L,
    ) {
    Ok(_) => ()
    Err(_) => die("第一份提交应通过")
  }
  match
    p.submit(
      d,
      desc=pid("urn:a@b", "v"),
      publisher="ops",
      now=0L,
      effective_at=0L,
    ) {
    Ok(_) => ()
    Err(_) => die("第二份提交应通过")
  }
  match
    p.request_warrant(d, urn="urn:a", version="b@v", publisher="ops", now=1L) {
    Ok(w) => assert_eq(w.urn, "urn:a")
    Err(_) => die("第一份证书应签发")
  }
  match
    p.request_warrant(d, urn="urn:a@b", version="v", publisher="ops", now=2L) {
    Ok(w) => assert_eq(w.urn, "urn:a@b")
    Err(_) => die("第二份证书应签发")
  }
  let w1 = p.warrant_of("urn:a", "b@v").unwrap()
  let w2 = p.warrant_of("urn:a@b", "v").unwrap()
  assert_eq(w1.urn, "urn:a")
  assert_eq(w1.version, "b@v")
  assert_eq(w2.urn, "urn:a@b")
  assert_eq(w2.version, "v")
  assert_true(p.warrant_of("urn:a", "v") is None)
}

///|
test "publication: Int32 序号越界报 BadValue，不静默截断" {
  let receipt_ok : Json = {
    "urn": "urn:agent:x",
    "version": "1",
    "digest": "d",
    "issuer": "iss",
    "publisher": "ops",
    "publishedAt": 1,
    "effectiveAt": 2,
    "auditSeq": Json::number(2147483648.0),
  }
  let receipt_err = try {
    let _ = @registry.PublishReceipt::from_json(receipt_ok)
    "no-error"
  } catch {
    BadValue(f, _) => f
    _ => "unexpected"
  }
  assert_eq(receipt_err, "auditSeq")
  let receipt_edge : Json = {
    "urn": "urn:agent:x",
    "version": "1",
    "digest": "d",
    "issuer": "iss",
    "publisher": "ops",
    "publishedAt": 1,
    "effectiveAt": 2,
    "auditSeq": Json::number(2147483647.0),
  }
  let edge = @registry.PublishReceipt::from_json(receipt_edge) catch {
    _ => die("Int32 上界应接受")
  }
  assert_eq(edge.audit_seq, 2147483647)
  let pub_ok : Json = {
    "urn": "urn:agent:x",
    "version": "1",
    "digest": "d",
    "publisher": "ops",
    "state": "submitted",
    "submittedAt": 0,
    "effectiveAt": 0,
    "publishedAt": null,
    "receiptSeq": Json::number(-2147483649.0),
    "publishRequest": null,
    "warrant": null,
  }
  let pub_err = try {
    let _ = @registry.Publication::from_json(pub_ok)
    "no-error"
  } catch {
    BadValue(f, _) => f
    _ => "unexpected"
  }
  assert_eq(pub_err, "receiptSeq")
}

///|
test "publication: check_description reports blank required fields" {
  match @registry.check_description(pid("urn:agent:cd", "1")) {
    Ok(_) => ()
    Err(_) => panic()
  }
  let bad = { ..pid("urn:agent:cd", "1"), description: "   ", }
  match @registry.check_description(bad) {
    Err(DescriptionIncomplete(field)) => assert_eq(field, "description")
    _ => panic()
  }
}
