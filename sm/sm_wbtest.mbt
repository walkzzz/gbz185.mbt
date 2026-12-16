// sm 包白盒测试：内部比较原语的边界语义（长度不等时的行为必须显式钉住）
// sm package white-box tests: boundary semantics of the internal comparator
// (what happens on unequal lengths must be pinned, not assumed).

///|
/// 32 字节全零串，仅第 i 字节置为 v
/// 32 zero bytes with only byte i set to v.
fn bytes_at(i : Int32, v : Byte) -> Bytes {
  let out : Array[Byte] = []
  for j in 0..<32 {
    out.push(if j == i { v } else { b'\x00' })
  }
  Bytes::from_array(out)
}

///|
test "bytes_lt compares by length first when widths differ" {
  // 长度不等：按长度比较，短串一律更小（定长大端整数比较的退化情形）
  assert_true(
    bytes_lt(Bytes::make(31, (1).to_byte()), Bytes::make(32, (0).to_byte())),
  )
  assert_true(
    !bytes_lt(Bytes::make(33, (0).to_byte()), Bytes::make(32, (0xff).to_byte())),
  )
  // 等长：逐字节大端字典序
  let one = bytes_at(31, b'\x01')
  assert_true(bytes_lt(bytes_at(31, b'\x00'), one))
  assert_true(!bytes_lt(one, bytes_at(31, b'\x00')))
  assert_true(!bytes_lt(one, one))
  // 首个不同字节决定结果，后面的字节不再看
  assert_true(bytes_lt(bytes_at(31, b'\xff'), bytes_at(0, b'\x80')))
  assert_true(!bytes_lt(bytes_at(0, b'\x80'), bytes_at(31, b'\xff')))
}

///|
test "bytes_nonzero only reports true for a real set bit" {
  assert_true(!bytes_nonzero(Bytes::make(32, b'\x00')))
  assert_true(bytes_nonzero(bytes_at(31, b'\x01')))
  assert_true(bytes_nonzero(bytes_at(0, b'\xff')))
  assert_true(bytes_nonzero(Bytes::make(1, b'\xff')))
}
