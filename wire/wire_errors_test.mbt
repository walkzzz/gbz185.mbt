// wire 层错误契约测试（JsonWireError 三分型的 code/message/part/to_json/Show 全覆盖）

///|
test "json wire error variants expose code message part" {
  let missing : @wire.JsonWireError = MissingField("aic")
  assert_eq(missing.code(), "WIRE-1001")
  assert_eq(missing.part(), "gbz185.wire")
  assert_true(missing.message().contains("aic"))
  assert_true(missing.to_string().contains("missing-field"))
  assert_true(missing.to_json().stringify().contains("missing-field"))

  let bad_type : @wire.JsonWireError = BadType("capabilities", "array")
  assert_eq(bad_type.code(), "WIRE-1002")
  assert_true(bad_type.message().contains("array"))
  assert_true(bad_type.to_string().contains("bad-type"))
  assert_true(bad_type.to_json().stringify().contains("array"))

  let bad_value : @wire.JsonWireError = BadValue("kind", "bogus")
  assert_eq(bad_value.code(), "WIRE-1003")
  assert_true(bad_value.message().contains("bogus"))
  assert_true(bad_value.to_string().contains("bad-value"))
  assert_true(bad_value.to_json().stringify().contains("bogus"))
}

///|
test "json helpers reject non-object and wrong types" {
  let non_object = try {
    let _ = @wire.json_string_field(("x" : Json), "k")
    ""
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(non_object, "object")

  let missing = try {
    let _ = @wire.json_string_field(Json::empty_object(), "k")
    ""
  } catch {
    MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "k")

  let bad_arr = try {
    let _ = @wire.json_string_array_opt({ "k": 1.0 }, "k")
    ""
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(bad_arr, "array")

  let bad_item = try {
    let _ = @wire.json_string_array_opt({ "k": [1.0] }, "k")
    ""
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(bad_item, "string-array")
}

///|
test "optional helpers treat null and absence as none" {
  assert_true(@wire.json_optional_string({ "k": Json::null() }, "k") is None)
  assert_true(@wire.json_optional_string(Json::empty_object(), "k") is None)
  assert_true(@wire.json_optional_int64({ "k": Json::null() }, "k") is None)
  assert_true(@wire.json_optional_int64(Json::empty_object(), "k") is None)
  assert_eq(@wire.json_optional_int64({ "k": 7.0 }, "k"), Some(7L))
  assert_eq(@wire.bytes_hex(@wire.seed32_bytes("abc")).length(), 64)
}

///|
test "strict json_string_array rejects absence, non-array and non-string items" {
  let missing = try {
    let _ = @wire.json_string_array(Json::empty_object(), "capabilities")
    ""
  } catch {
    MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "capabilities")
  let bad_arr = try {
    let _ = @wire.json_string_array({ "capabilities": "x" }, "capabilities")
    ""
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(bad_arr, "array")
  let bad_item = try {
    let _ = @wire.json_string_array({ "capabilities": [1.0] }, "capabilities")
    ""
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(bad_item, "string-array")
}

///|
test "optional bool and any helpers reject wrong shapes and accept null" {
  let bad_bool = try {
    let _ = @wire.json_optional_bool({ "k": "x" }, "k")
    ""
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(bad_bool, "boolean|null")
  let bad_any = try {
    let _ = @wire.json_optional_any(Json::number(9.0), "k")
    ""
  } catch {
    BadType(_, _) => "bad-type"
    _ => "unexpected"
  }
  assert_eq(bad_any, "bad-type")
  assert_eq(@wire.json_optional_bool({ "k": true }, "k"), Some(true))
  assert_eq(@wire.json_optional_bool({ "k": false }, "k"), Some(false))
  assert_true(@wire.json_optional_bool({ "k": Json::null() }, "k") is None)
  assert_true(@wire.json_optional_any({ "k": Json::null() }, "k") is None)
  assert_true(@wire.json_optional_any(Json::empty_object(), "k") is None)
}

///|
test "int64 field distinguishes missing key from wrong type" {
  let missing = try {
    let _ = @wire.json_int64_field(Json::empty_object(), "k")
    ""
  } catch {
    MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "k")
  let wrong_type = try {
    let _ = @wire.json_int64_field({ "k": "abc" }, "k")
    "no-error"
  } catch {
    BadType(f, want) => "\{f}:\{want}"
    _ => "unexpected"
  }
  assert_eq(wrong_type, "k:number")
  let bool_type = try {
    let _ = @wire.json_int64_field({ "k": true }, "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(bool_type, "number")
  assert_eq(@wire.json_int64_field({ "k": 7.0 }, "k"), 7L)
  // 整值性：小数不能被静默截断（1.9 既不是 1 也不是 2，必须报错）
  let frac_type = try {
    let _ = @wire.json_int64_field({ "k": 1.9 }, "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(frac_type, "integer")
  let opt_frac = try {
    let _ = @wire.json_optional_int64({ "k": 1.9 }, "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(opt_frac, "integer")
}

///|
test "strict object field rejects non-object values" {
  let missing = try {
    let _ = @wire.json_object_field_strict(Json::empty_object(), "k")
    "no-error"
  } catch {
    MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing, "k")
  let wrong_type = try {
    let _ = @wire.json_object_field_strict({ "k": "x" }, "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(wrong_type, "object")
  let arr_type = try {
    let _ = @wire.json_object_field_strict({ "k": [1.0] }, "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(arr_type, "object")
  assert_true(
    @wire.json_object_field_strict({ "k": { "a": "b" } }, "k") is Object(_),
  )
}

///|
test "optional object field is strict when present, none when absent" {
  assert_true(@wire.json_optional_object(Json::empty_object(), "k") is None)
  assert_true(@wire.json_optional_object({ "k": Json::null() }, "k") is None)
  let wrong_type = try {
    let _ = @wire.json_optional_object({ "k": "x" }, "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(wrong_type, "object")
  assert_true(
    @wire.json_optional_object({ "k": { "a": "b" } }, "k") is Some(Object(_)),
  )
}

///|
test "helpers reject non-object roots and mixed wrong types (strict tri-class)" {
  let s_arr_root = try {
    let _ = @wire.json_string_array("x", "k")
    ""
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(s_arr_root, "object")
  let bad_bool = try {
    let _ = @wire.json_bool_field({ "k": "x" }, "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(bad_bool, "boolean")
  let bool_root = try {
    let _ = @wire.json_bool_field(Json::number(1.0), "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(bool_root, "object")
  let opt_str = try {
    let _ = @wire.json_optional_string({ "k": 1.0 }, "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(opt_str, "string|null")
  let obj_root = try {
    let _ = @wire.json_object_field(Json::number(1.0), "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(obj_root, "object")
  let strict_root = try {
    let _ = @wire.json_object_field_strict("x", "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(strict_root, "object")
  let opt_obj_root = try {
    let _ = @wire.json_optional_object(true, "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(opt_obj_root, "object")
  let opt_int = try {
    let _ = @wire.json_optional_int64({ "k": "x" }, "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(opt_int, "number|null")
  let opt_int_root = try {
    let _ = @wire.json_optional_int64("x", "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(opt_int_root, "object")
  assert_true(@wire.json_optional_bool(Json::empty_object(), "k") is None)
  let opt_bool_root = try {
    let _ = @wire.json_optional_bool(Json::number(1.0), "k")
    "no-error"
  } catch {
    BadType(_, want) => want
    _ => "unexpected"
  }
  assert_eq(opt_bool_root, "object")
}

///|
/// 非对象输入：可选字符串助手必须报 `BadType(..., "object")`，
/// 不能因为「取不到键」就当成字段缺失返回 None——那是把类型错误说成缺省。
test "optional string helper on a non-object reports object, not absence" {
  let want = try {
    let _ = @wire.json_optional_string(Json::string("not-an-object"), "k")
    "no-error"
  } catch {
    BadType(_, w) => w
    _ => "unexpected"
  }
  assert_eq(want, "object")
  // 对照：对象里确实没有这个键，才返回 None。
  assert_true(@wire.json_optional_string(Json::empty_object(), "k") is None)
}

///|
test "string and bool fields distinguish missing from wrong-type (tri-class)" {
  // 字段存在但类型错 → BadType（不能伪装成“缺失”）
  let wrong_values : Array[Json] = [
    { "k": Json::null() },
    { "k": 1.0 },
    { "k": true },
    { "k": [Json::string("x")] },
    { "k": { "a": "b" } },
  ]
  for j in wrong_values {
    let got = try {
      let _ = @wire.json_string_field(j, "k")
      "no-error"
    } catch {
      BadType(f, want) => "\{f}:\{want}"
      _ => "unexpected"
    }
    assert_eq(got, "k:string")
  }
  let missing_str = try {
    let _ = @wire.json_string_field(Json::empty_object(), "k")
    "no-error"
  } catch {
    MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_str, "k")
  // 布尔字段：缺失 → MissingField，存在但类型错 → BadType
  let missing_bool = try {
    let _ = @wire.json_bool_field(Json::empty_object(), "k")
    "no-error"
  } catch {
    MissingField(f) => f
    _ => "unexpected"
  }
  assert_eq(missing_bool, "k")
  let wrong_bool = try {
    let _ = @wire.json_bool_field({ "k": "true" }, "k")
    "no-error"
  } catch {
    BadType(f, want) => "\{f}:\{want}"
    _ => "unexpected"
  }
  assert_eq(wrong_bool, "k:boolean")
  // 非对象根仍是 BadType(object)，与上面两类不混
  let wrong_root = try {
    let _ = @wire.json_bool_field(Json::number(1.0), "k")
    "no-error"
  } catch {
    BadType(f, want) => "\{f}:\{want}"
    _ => "unexpected"
  }
  assert_eq(wrong_root, "k:object")
}

///|
test "int64 fields reject non-finite and out-of-safe-domain numbers" {
  let inf = 1.0 / 0.0
  let nan = 0.0 / 0.0
  let cases : Array[Json] = [
    Json::number(inf),
    Json::number(-inf),
    Json::number(nan),
    Json::number(1.0e16),
    Json::number(1.0e300),
    Json::number(-1.0e300),
    Json::number(9007199254740992.0),
    Json::number(-9007199254740992.0),
  ]
  for j in cases {
    let got = try {
      let _ = @wire.json_int64_field({ "k": j }, "k")
      "no-error"
    } catch {
      BadType(f, want) => "\{f}:\{want}"
      _ => "unexpected"
    }
    assert_eq(got, "k:integer")
    let got_opt = try {
      let _ = @wire.json_optional_int64({ "k": j }, "k")
      "no-error"
    } catch {
      BadType(f, want) => "\{f}:\{want}"
      _ => "unexpected"
    }
    assert_eq(got_opt, "k:integer")
  }
  // 安全域边界仍可解码：±(2^53 - 1)
  let max_safe = 9007199254740991.0
  assert_eq(
    @wire.json_int64_field({ "k": Json::number(max_safe) }, "k") catch {
      _ => panic()
    },
    9007199254740991L,
  )
  assert_eq(
    @wire.json_optional_int64({ "k": Json::number(-max_safe) }, "k") catch {
      _ => panic()
    },
    Some(-9007199254740991L),
  )
}
