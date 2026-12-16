// GB/T 32907 SM4 分组密码：GCM 认证加密 + CBC/PKCS7 填充
// （薄包装 mooncry 原语；前置边界校验防 abort，错误契约对齐 wire）
// GB/T 32907 SM4 block cipher: GCM AEAD + CBC/PKCS7 (thin wrapper over mooncry;
// pre-validation prevents aborts, aligned with the wire error contract)

///|
/// SM4-GCM 输出：密文 + 16 字节认证标签
/// SM4-GCM output: ciphertext + 16-byte authentication tag.
pub(all) struct GcmResult {
  ciphertext : Bytes
  tag : Bytes
}

///|
/// SM4-GCM 加密（16 字节 key、12 字节 IV，16 字节 tag）
/// SM4-GCM encrypt (16-byte key, 12-byte IV, 16-byte tag).
pub fn sm4_gcm_encrypt(
  plaintext : Bytes,
  key : Bytes,
  iv : Bytes,
  aad : Bytes,
) -> GcmResult raise SmError {
  guard key.length() == 16 else { raise InvalidKey("key must be 16 bytes") }
  guard iv.length() == 12 else { raise InvalidIv("iv must be 12 bytes") }
  let { ct, tag, } = @mooncry.sm4_gcm_encrypt(plaintext, key, iv, aad)
  { ciphertext: ct, tag, }
}

///|
/// SM4-GCM 解密（先验证 tag）：验证失败 → AuthFailed，tag 形状错误 → InvalidData
/// SM4-GCM decrypt (tag verified first): bad tag → AuthFailed, wrong tag shape → InvalidData.
pub fn sm4_gcm_decrypt(
  ciphertext : Bytes,
  key : Bytes,
  iv : Bytes,
  aad : Bytes,
  tag : Bytes,
) -> Bytes raise SmError {
  guard key.length() == 16 else { raise InvalidKey("key must be 16 bytes") }
  guard iv.length() == 12 else { raise InvalidIv("iv must be 12 bytes") }
  guard tag.length() == 16 else { raise InvalidData("tag must be 16 bytes") }
  match @mooncry.sm4_gcm_decrypt(ciphertext, key, iv, aad, tag) {
    Ok(pt) => pt
    Err(_) => raise AuthFailed("tag verification failed")
  }
}

///|
/// SM4-CBC 加密（PKCS7 填充；16 字节 key/iv）
/// SM4-CBC encrypt with PKCS7 padding (16-byte key/iv).
pub fn sm4_cbc_encrypt(
  plaintext : Bytes,
  key : Bytes,
  iv : Bytes,
) -> Bytes raise SmError {
  guard key.length() == 16 else { raise InvalidKey("key must be 16 bytes") }
  guard iv.length() == 16 else { raise InvalidIv("iv must be 16 bytes") }
  @mooncry.sm4_cbc_encrypt(key, iv, pkcs7_pad(plaintext))
}

///|
/// SM4-CBC 解密（剥离 PKCS7 填充）：填充非法 → InvalidPadding
/// SM4-CBC decrypt with PKCS7 unpadding: bad padding → InvalidPadding.
pub fn sm4_cbc_decrypt(
  ciphertext : Bytes,
  key : Bytes,
  iv : Bytes,
) -> Bytes raise SmError {
  guard key.length() == 16 else { raise InvalidKey("key must be 16 bytes") }
  guard iv.length() == 16 else { raise InvalidIv("iv must be 16 bytes") }
  guard ciphertext.length() > 0 && ciphertext.length() % 16 == 0 else {
    raise InvalidData("ciphertext must be a nonzero multiple of 16 bytes")
  }
  match @mooncry.sm4_cbc_decrypt_or(key, iv, ciphertext) {
    Ok(raw) => pkcs7_unpad(raw)
    // 防御臂：长度已在上面守住，正常路径不会到这里；保留是为了「上游若改了错误契约，
    // 仍然失败关闭而不是把半截明文返回」。1 个插桩点，见 known-gaps GAP-41。
    // Defensive arm: the length guard above makes it unreachable today; kept so an upstream
    // error-contract change fails closed instead of returning partial plaintext (GAP-41).
    Err(_) =>
      raise InvalidData("ciphertext must be a nonzero multiple of 16 bytes")
  }
}

///|
/// PKCS7 填充（16 字节块；空输入填充 16 字节 0x10）
/// PKCS7 padding (16-byte blocks; empty input pads to 16 bytes of 0x10).
fn pkcs7_pad(data : Bytes) -> Bytes {
  let n = data.length()
  let pad = 16 - n % 16
  let out : Array[Byte] = []
  for i in 0..<n {
    out.push(data[i])
  }
  for _ in 0..<pad {
    out.push(pad.to_byte())
  }
  Bytes::from_array(out)
}

///|
/// PKCS7 去填充：末尾 pad 字节须 ∈ [1,16] 且填充段全部等于 pad，否则 InvalidPadding
/// PKCS7 unpadding: the trailing pad byte must be in [1,16] with all pad bytes equal,
/// otherwise InvalidPadding. Caller guarantees a nonzero length.
fn pkcs7_unpad(data : Bytes) -> Bytes raise SmError {
  let n = data.length()
  let pad = data[n - 1].to_int()
  guard pad >= 1 && pad <= 16 else {
    raise InvalidPadding("bad pad length \{pad}")
  }
  for i in 0..<pad {
    guard data[n - 1 - i].to_int() == pad else {
      raise InvalidPadding("bad pad byte at offset \{n - 1 - i}")
    }
  }
  let out : Array[Byte] = []
  for i in 0..<(n - pad) {
    out.push(data[i])
  }
  Bytes::from_array(out)
}
