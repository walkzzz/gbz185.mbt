// GB/Z 185.3 §9.2 b)3) 范围代数回归：子集判定与请求覆盖。
// 重点：子集合里的 "*" 是「请求全量」，不是「随便放行」——父集合必须也显式含 "*"。

///|
test "scope_subset: 具名能力按名字判定" {
  assert_true(@registry.scope_subset(["cap:read"], ["cap:read", "cap:write"]))
  assert_true(@registry.scope_subset([], ["cap:read"]))
  assert_false(@registry.scope_subset(["cap:admin"], ["cap:read"]))
  assert_true(
    @registry.scope_subset(["cap:read", "cap:write"], ["cap:read", "cap:write"]),
  )
}

///|
test "scope_subset: 父集合含 \"*\" 覆盖任意请求" {
  assert_true(@registry.scope_subset(["cap:read"], ["*"]))
  assert_true(@registry.scope_subset(["cap:read", "cap:write"], ["*"]))
  assert_true(@registry.scope_subset([], ["*"]))
}

///|
test "scope_subset: 子集合含 \"*\" 必须父集合也含 \"*\"（不得借通配提权）" {
  assert_false(@registry.scope_subset(["*"], ["cap:read"]))
  assert_false(@registry.scope_subset(["*"], ["cap:read", "cap:write"]))
  assert_false(
    @registry.scope_subset(["cap:read", "*"], ["cap:read", "cap:write"]),
  )
  assert_true(@registry.scope_subset(["*"], ["*"]))
  assert_true(@registry.scope_subset(["cap:read", "*"], ["*"]))
}

///|
test "scope_covers: 请求 \"*\" 不能被具名授权覆盖" {
  assert_false(@registry.scope_covers(["cap:read"], ["*"]))
  assert_true(@registry.scope_covers(["*"], ["*"]))
  assert_true(@registry.scope_covers(["*"], ["cap:read", "cap:write"]))
  assert_true(@registry.scope_covers(["cap:read", "cap:write"], ["cap:read"]))
  assert_false(@registry.scope_covers(["cap:read"], ["cap:write"]))
  // 空请求 = 不限制范围（沿用既有语义）
  assert_true(@registry.scope_covers(["cap:read"], []))
}

///|
test "scope_text: 逗号分隔且保持给定顺序" {
  assert_eq(@registry.scope_text([]), "")
  assert_eq(@registry.scope_text(["cap:read"]), "cap:read")
  assert_eq(
    @registry.scope_text(["cap:write", "cap:read"]),
    "cap:write,cap:read",
  )
}

///|
test "scope_text: 元素转义后不同数组不再撞成同一规范文本" {
  // 旧的裸逗号拼接：["a,b"] 与 ["a","b"] 都得到 "a,b"
  assert_true(@registry.scope_text(["a,b"]) != @registry.scope_text(["a", "b"]))
  // 换行/回车不能进入规范文本的换行分隔结构
  assert_false(@registry.scope_text(["a\nb"]).contains("\n"))
  assert_false(@registry.scope_text(["a\rb"]).contains("\r"))
  assert_true(
    @registry.scope_text(["a\nb"]) != @registry.scope_text(["a", "b"]),
  )
  // 反斜杠本身被转义，编码是单射的：字面 "\," 与转义出的 "\,"
  assert_true(@registry.scope_text(["a\\,b"]) != @registry.scope_text(["a,b"]))
  // 普通能力标识逐字不变（历史签名兼容）
  assert_eq(
    @registry.scope_text(["cap:read", "cap:write"]),
    "cap:read,cap:write",
  )
}
