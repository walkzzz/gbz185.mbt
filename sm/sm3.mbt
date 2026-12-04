// GB/T 32905 SM3 密码杂凑函数（薄包装 mooncry 原语；无输入边界可失败）
// GB/T 32905 SM3 hash (thin wrapper over the mooncry primitive; no fallible input boundary)

///|
/// SM3 杂凑（GB/T 32905-2016）：任意长度输入 → 32 字节摘要
/// SM3 hash (GB/T 32905-2016): any-length input → 32-byte digest.
pub fn sm3(data : Bytes) -> Bytes {
  @mooncry.sm3(data)
}

///|
/// SM3 摘要的小写 hex 形式
/// SM3 digest as a lowercase hex string.
pub fn sm3_hex(data : Bytes) -> String {
  @wire.bytes_hex(@mooncry.sm3(data))
}
