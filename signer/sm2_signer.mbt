// GB/Z 185.3 §9 鉴别断言的国密签名适配层（native-only）。
// 把 registry 的 AssertionSigner 契约接到 sm 包的 SM2 实现上，让「断言完整性保护」
// 在库内有一个真实、可运行的实现，而不是只留一个注入点。
//
// Identity-authentication assertion signer backed by SM2 (native only). This wires
// the registry's AssertionSigner contract to the sm package so assertion integrity
// has a real implementation inside the library, not just an injection point.
//
// 随机数 k 由调用方注入（sans-I/O）：生产环境必须每次返回独立均匀的 32 字节，
// 复用 k 会泄露私钥（GB/T 32918 要求）；测试用固定 k 以保持可复现。

///|
/// 默认 SM2 用户标识（GB/T 32918 推荐缺省值，16 字节）。
pub let sm2_default_id : Bytes = b"1234567812345678"

///|
/// SM2 断言签名器：sign 输出 64 字节 r||s 的十六进制串，verify 用同一私钥导出的
/// 公钥验签；任何底层错误都退化为空串 / false（契约不抛异常）。
pub(all) struct Sm2AssertionSigner {
  priv sk : Bytes
  priv id : Bytes
  priv rand : (Int32) -> Bytes
}

///|
pub fn Sm2AssertionSigner::new(
  sk : Bytes,
  id : Bytes,
  rand : (Int32) -> Bytes,
) -> Sm2AssertionSigner {
  { sk, id, rand, }
}

///|
pub fn Sm2AssertionSigner::with_default_id(
  sk : Bytes,
  rand : (Int32) -> Bytes,
) -> Sm2AssertionSigner {
  { sk, id: sm2_default_id, rand, }
}

///|
pub fn Sm2AssertionSigner::public_key(
  self : Sm2AssertionSigner,
) -> Bytes raise @sm.SmError {
  @sm.sm2_public_key(self.sk)
}

///|
pub fn Sm2AssertionSigner::signing_id(self : Sm2AssertionSigner) -> Bytes {
  self.id
}

///|
fn hex_value(c : UInt16) -> Int32? {
  let v = c.to_int()
  let zero = '0'.to_int()
  let nine = '9'.to_int()
  let a = 'a'.to_int()
  let f = 'f'.to_int()
  let ua = 'A'.to_int()
  let uf = 'F'.to_int()
  if v >= zero && v <= nine {
    Some(v - zero)
  } else if v >= a && v <= f {
    Some(v - a + 10)
  } else if v >= ua && v <= uf {
    Some(v - ua + 10)
  } else {
    None
  }
}

///|
/// 十六进制串转字节；非法输入返回 None（不做部分解析）。
pub fn signer_hex_bytes(s : String) -> Bytes? {
  let n = s.length()
  if n % 2 != 0 {
    return None
  }
  let out : Array[Byte] = []
  let mut i = 0
  while i < n {
    match (hex_value(s[i]), hex_value(s[i + 1])) {
      (Some(hi), Some(lo)) => out.push((hi * 16 + lo).to_byte())
      _ => return None
    }
    i = i + 2
  }
  Some(Bytes::from_array(out))
}

///|
/// 对规范串签名，返回小写十六进制（失败时为空串）。
pub fn Sm2AssertionSigner::sign_claims(
  self : Sm2AssertionSigner,
  claims : String,
) -> String {
  @wire.bytes_hex(
    @sm.sm2_sign(self.sk, @utf8.encode(claims), self.id, self.rand),
  ) catch {
    _ => ""
  }
}

///|
/// 校验规范串的签名（长度/编码/密钥不符一律 false）。
pub fn Sm2AssertionSigner::verify_claims(
  self : Sm2AssertionSigner,
  claims : String,
  mac : String,
) -> Bool {
  match signer_hex_bytes(mac) {
    None => false
    Some(sig) =>
      if sig.length() != 64 {
        false
      } else {
        @sm.sm2_verify(
          @sm.sm2_public_key(self.sk),
          @utf8.encode(claims),
          self.id,
          sig,
        ) catch {
          _ => false
        }
      }
  }
}

///|
pub impl @registry.AssertionSigner for Sm2AssertionSigner with fn sign(
  self,
  claims,
) {
  self.sign_claims(claims)
}

///|
pub impl @registry.AssertionSigner for Sm2AssertionSigner with fn verify(
  self,
  claims,
  mac,
) {
  self.verify_claims(claims, mac)
}
