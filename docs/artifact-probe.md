# 制品探针：已发布版本能不能用（0.15.0）

> 状态：【现行 · 0.15.0】｜责任：walkzzz｜本文记录一次真实复现：从 mooncakes 拉取已发布版本，用公开 API 跑通 185.4 §7/§8，不复用仓库源码。

## 1. 为什么要有这一条

`moon publish` 的 `Server status: 200 OK` 只证明**上传成功、构建通过**，不证明**别人 `moon add` 之后能用**。初审材料里「复验：`moon add walkzzz/gbz185.mbt@0.15.0`」这句话如果没人真跑过，就还是一句承诺。本文就是那条承诺的实测记录。

## 2. 复现步骤（约 1 分钟）

```bash
mkdir probe && cd probe
moon new . --name gbz185probe --user probe     # 建一个空模块
moon add walkzzz/gbz185.mbt@0.15.0             # 拉已发布制品
```

把下面的 `cmd/main/main.mbt` 与 `cmd/main/moon.pkg` 覆盖进工程，然后：

```bash
moon run cmd/main --target native
```

### 2.1 `cmd/main/moon.pkg`

```text
import {
  "walkzzz/gbz185.mbt/registry",
  "walkzzz/gbz185.mbt/capability",
}

pkgtype(kind: "executable")
```

### 2.2 `cmd/main/main.mbt`

```moonbit
// 制品探针：只用 mooncakes 上的 walkzzz/gbz185.mbt@0.15.0，跑一遍 185.4 §7（证书/附加信息）/§8（载荷/生效）的公开 API。

struct Digest {}

impl @registry.EventDigest for Digest with fn digest(_self, s) {
  "d" + s.length().to_string()
}

struct AdmitAll {}

impl @registry.PublisherGate for AdmitAll with fn admit(_self, _urn, _publisher) {
  Ok(())
}

struct DenyInactive {}

impl @registry.PublisherGate for DenyInactive with fn admit(_self, urn, _publisher) {
  Err(IdentityNotActive(urn))
}

fn desc(v : String, note : String) -> @capability.AgentDescription {
  {
    agent_id: "urn:agent:probe",
    name: "probe",
    alias_name: None,
    version: v,
    description: "artifact probe " + note,
    icon_address: None,
    provider: "probe",
    access_address: None,
    access_method: ["mcp"],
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

fn state_text(cr : @registry.ChangeRequest) -> String {
  match cr.state {
    Requested => "requested"
    Approved => "approved"
    Rejected => "rejected"
    Applied => "applied"
  }
}

fn main {
  let d = Digest::{ }
  let urn = "urn:agent:probe"
  let pubr = "urn:agent:ops"
  // §7 c) 规范串：同一描述稳定，改一个字段就变
  let a = @capability.canonical_description_text(desc("1.0.0", "p1"))
  let b = @capability.canonical_description_text(desc("1.0.0", "p1"))
  let c = @capability.canonical_description_text(desc("1.0.0", "p2"))
  println("canonical: stable=\{a == b} sensitive=\{a != c}")
  // §7 b) gate 拒绝：身份不活跃必须挡住
  let p1 = @registry.DescriptionPublisher::new()
  let _ = p1.submit(d, desc=desc("1.0.0", "p1"), publisher=pubr, now=0L, effective_at=0L)
  match p1.verify(d, DenyInactive::{ }, urn~, version="1.0.0", now=1L) {
    Err(IdentityNotActive(u)) => println("gate denies: \{u}")
    _ => println("gate denies: UNEXPECTED")
  }
  // §7 a) 默认要求证书：不带证书发布必须被拒
  let p2 = @registry.DescriptionPublisher::new()
  let _ = p2.submit(d, desc=desc("1.0.0", "p1"), publisher=pubr, now=0L, effective_at=0L)
  let _ = p2.verify(d, AdmitAll::{ }, urn~, version="1.0.0", now=1L)
  match p2.publish(d, urn~, version="1.0.0", now=2L) {
    Err(WarrantRequired) => println("no warrant: rejected")
    _ => println("no warrant: UNEXPECTED")
  }
  // §7 a) 签发证书 → 持证发布 → 回执
  match p2.request_warrant(d, urn~, version="1.0.0", publisher=pubr, now=2L) {
    Ok(w) => {
      println(
        "warrant: urn=\{w.urn} version=\{w.version} digest=\{w.registered_digest} key=\{w.key_digest}",
      )
      match p2.publish(d, urn~, version="1.0.0", now=3L, warrant=Some(w)) {
        Ok(r) =>
          println(
            "receipt: urn=\{r.urn} version=\{r.version} digest=\{r.digest} audit_seq=\{r.audit_seq}",
          )
        Err(_) => println("receipt: UNEXPECTED")
      }
    }
    Err(_) => println("warrant: UNEXPECTED")
  }
  let _ = p2.activate(d, urn~, now=4L)
  println(
    "live: \{p2.live(urn) is Some(_)} receipts=\{p2.receipt_count()} audit=\{p2.audit_entries().length()}",
  )
  // §8 a) 变更载荷：缺 registered_info 必须被拒
  match p2.request_change(
    d,
    urn~,
    kind=Modify,
    summary="rename skill",
    requester="urn:agent:owner",
    registered_info="",
    now=5L,
  ) {
    Err(RegistrationInfoRequired) => println("change payload: rejected")
    _ => println("change payload: UNEXPECTED")
  }
  // §8 a)+d) 变更全路径：申请 → 批准 → 新版上线 → 生效
  match p2.request_change(
    d,
    urn~,
    kind=Modify,
    summary="rename skill",
    requester="urn:agent:owner",
    registered_info="desc@2",
    publish_request=Some(@registry.PublishRequest::new(regions=["CN"], open_beta=false)),
    now=5L,
  ) {
    Ok(change_id) => {
      let _ = p2.decide_change(d, id=change_id, approve=true, now=6L)
      // 未换版时先应用一次：必须不算生效
      match p2.apply_change(d, id=change_id, now=7L) {
        Err(ChangeNotEffective(_)) => println("apply before new version: not effective")
        _ => println("apply before new version: UNEXPECTED")
      }
      let _ = p2.submit(
        d,
        desc=desc("1.0.1", "p1"),
        publisher=pubr,
        now=8L,
        effective_at=8L,
      )
      let _ = p2.verify(d, AdmitAll::{ }, urn~, version="1.0.1", now=9L)
      match p2.request_warrant(d, urn~, version="1.0.1", publisher=pubr, now=9L) {
        Ok(w2) => {
          let _ = p2.publish(d, urn~, version="1.0.1", now=10L, warrant=Some(w2))
          let _ = p2.activate(d, urn~, now=11L)
          let _ = p2.apply_change(d, id=change_id, now=12L)
          let st = match p2.change(change_id) {
            Some(cr) => state_text(cr)
            None => "missing"
          }
          println("change: \{change_id} state=\{st} live_version=\{p2.live(urn).unwrap().version}")
        }
        Err(_) => println("change: UNEXPECTED")
      }
    }
    Err(_) => println("change: UNEXPECTED")
  }
  // §7 e) 撤回即不可发现
  let _ = p2.withdraw(d, urn~, now=13L, reason="retired")
  println("after withdraw live: \{p2.live(urn) is Some(_)}")
  println("audit head len=\{p2.audit_head().length()}")
}
```

## 3. 实测输出（2026-12-18，Windows / moon 0.1.20261126 / `--target native`）

> 版本说明：`@0.14.1`、`@0.14.2` 的探针只跑 §7 a–e 旧路径；`@0.15.0` 的探针改跑证书、附加信息、变更载荷与生效判据，下面是 `moon add walkzzz/gbz185.mbt@0.15.0` 的实测输出。

```text
canonical: stable=true sensitive=true
gate denies: urn:agent:probe
no warrant: rejected
warrant: urn=urn:agent:probe version=1.0.0 digest=d213 key=
receipt: urn=urn:agent:probe version=1.0.0 digest=d213 audit_seq=3
live: true receipts=1 audit=5
change payload: rejected
apply before new version: not effective
change: chg:0 state=applied live_version=1.0.1
after withdraw live: false
audit head len=3
```

逐行读法：

- `stable=true / sensitive=true`：同一描述两次摘要相同，只改 `description` 一个字段摘要就变——规范串真的把字段吃进去了，不是常量。
- `gate denies: urn:agent:probe`：注入的 `PublisherGate` 拒绝时，`verify` 返回 `Err(IdentityNotActive(urn))`，状态不会偷偷推进。
- `no warrant: rejected`：默认 `require_warrant=true`，不带 §7 a) 证书的发布请求被 `WarrantRequired` 挡住——这正是本轮补的条款。
- `warrant: … digest=d213 key=`：证书按在途摘要 `d213` 签发；`key` 为空是因为探针没传 `key_digest`（原文「宜含公钥或证书摘要」，摘要已在 `registered_digest`）。
- `receipt: … audit_seq=3`：提交、核验、签发证书各占一个审计位次，发布回执落在第 3 位。
- `live: true … audit=5`：上线槽位有值，审计链五条（submit / verify / warrant / publish / activate）。
- `change payload: rejected`：§8 a) 要求变更申请带注册信息，空白即 `RegistrationInfoRequired`。
- `apply before new version: not effective`：§8 d) 的生效判据——批准后新版没上线就应用，判 `ChangeNotEffective`，不伪造成已生效。
- `change: chg:0 state=applied live_version=1.0.1`：新版上线后重新应用才 `Applied`，且上线版本确实是 1.0.1。
- `after withdraw live: false`：撤回立即清空上线槽位——撤回即不可发现。

## 4. 这条探针证明什么、不证明什么

**证明**：发布出去的制品可被独立模块拉取、公开 API 无需额外适配即可组合、§7（证书、附加信息）/§8（载荷、生效判据）的关键语义在制品上成立。

**不证明**：不证明跨实现互操作（GAP-13 相关，需真实对端）；不证明性能；不证明 `PublishReceipt` / `PublishWarrant` 能当第三方时间戳（二者都是库内证据，见 GAP-45）。

## 5. 为什么不把探针放进仓库

它是**独立模块**（依赖已发布版本，而不是本仓库源码）。放进主模块会让 `moon package` 把一份嵌套 `moon.mod` 打进制品，反而污染发布物。所以本文保留完整源码与实测输出，谁都能在 1 分钟内复现。
