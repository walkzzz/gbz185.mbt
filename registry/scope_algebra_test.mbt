// GB/Z 185.3 §9.2 b)3) 范围代数穷举回归（0.8.2 加固）：
// 小宇宙 {cap:read, cap:write, cap:admin, "*"} 的全部 16 个子集，两两 256 组与三元 4096 组，
// 逐组比对「规范语义」参考实现，并验证自反 / 传递 / 通配支配 / 通配不隐含四条代数律。
// 参考实现按语义独立编写，不复用被测实现的循环形状——避免用同一种写法证明自己。

///|
let sa_universe : Array[String] = ["cap:read", "cap:write", "cap:admin", "*"]

///|
fn sa_has(scope : Array[String], name : String) -> Bool {
  for s in scope {
    if s == name {
      return true
    }
  }
  false
}

///|
fn sa_subset_of(mask : Int32) -> Array[String] {
  let out : Array[String] = []
  for i, s in sa_universe {
    if ((mask >> i) & 1) == 1 {
      out.push(s)
    }
  }
  out
}

///|
/// 规范语义：全量只能被全量覆盖；具名元素逐名包含（父集合含 "*" 时任意具名都满足）。
fn sa_oracle(sub : Array[String], sup : Array[String]) -> Bool {
  if sa_has(sub, "*") {
    return sa_has(sup, "*")
  }
  let sup_all = sa_has(sup, "*")
  for s in sub {
    if !sup_all && !sa_has(sup, s) {
      return false
    }
  }
  true
}

///|
test "scope algebra: 256 组子集判定与参考语义逐组一致" {
  for mi in 0..<=15 {
    let sub = sa_subset_of(mi)
    // 自反：任何集合包含自己（含含 "*" 的集合）
    assert_true(@registry.scope_subset(sub, sub))
    for mj in 0..<=15 {
      let sup = sa_subset_of(mj)
      assert_eq(@registry.scope_subset(sub, sup), sa_oracle(sub, sup))
      // 请求覆盖等价于「请求为空或请求 ⊆ 授予」——空请求沿用不限制语义
      assert_eq(
        @registry.scope_covers(sup, sub),
        sub.length() == 0 || sa_oracle(sub, sup),
      )
    }
  }
}

///|
test "scope algebra: 传递律在 4096 组三元上成立" {
  for mi in 0..<=15 {
    let a = sa_subset_of(mi)
    for mj in 0..<=15 {
      let b = sa_subset_of(mj)
      if !@registry.scope_subset(a, b) {
        continue
      }
      for mk in 0..<=15 {
        let c = sa_subset_of(mk)
        if @registry.scope_subset(b, c) {
          assert_true(@registry.scope_subset(a, c))
        }
      }
    }
  }
}

///|
test "scope algebra: 通配只朝上支配，不隐含在具名集合里" {
  let names = ["cap:read", "cap:write", "cap:admin"]
  // 任何集合都被 "*" 支配
  assert_true(@registry.scope_subset(names, ["*"]))
  assert_true(@registry.scope_subset([], ["*"]))
  // 反向一律不成立：具名授权不等于全量授权
  assert_false(@registry.scope_subset(["*"], names))
  assert_false(@registry.scope_subset(["*"], []))
  // 授予侧单调：扩大授予不会让原本可通过的请求被拒
  for mi in 0..<=15 {
    let narrow = sa_subset_of(mi)
    let wide = sa_subset_of(mi | 8)
    for mj in 0..<=15 {
      let req = sa_subset_of(mj)
      if @registry.scope_covers(narrow, req) {
        assert_true(@registry.scope_covers(wide, req))
      }
    }
  }
}

///|
test "scope algebra: 畸形范围字符串按字面比较，不做归一化（fail-closed）" {
  let granted = ["cap:read"]
  for weird in ["", " ", "CAP:READ", "cap:read ", " cap:read", "cap:*", "**"] {
    assert_false(@registry.scope_covers(granted, [weird]))
  }
  // 授予侧写了畸形串也不会误放行正常请求
  assert_false(@registry.scope_covers(["* "], ["cap:read"]))
  assert_true(@registry.scope_covers(["cap:read"], ["cap:read"]))
}
