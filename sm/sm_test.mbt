// sm 包黑盒测试：SM3/SM2 国标 KAT + SM4 往返/篡改/边界 + SmError 错误契约
// sm package black-box tests: GB-standard KATs for SM3/SM2 + SM4 round-trip/tamper/boundary + SmError contract

///|
/// 翻转第 i 个字节（篡改测试助手）
/// Flip the i-th byte (tamper-test helper).
fn flip_byte(b : Bytes, i : Int32) -> Bytes {
  let out : Array[Byte] = []
  for j in 0..<b.length() {
    let v = b[j].to_int()
    out.push(if j == i { (v ^ 0x01).to_byte() } else { b[j] })
  }
  Bytes::from_array(out)
}

///|
test "sm error variants expose code message domain" {
  let errors : Array[@sm.SmError] = [
    InvalidKey("k"),
    InvalidIv("iv"),
    InvalidData("d"),
    InvalidId("id"),
    InvalidPublicKey("pk"),
    InvalidSignature("sig"),
    AuthFailed("auth"),
    InvalidPadding("pad"),
  ]
  let codes : Array[String] = []
  for e in errors {
    codes.push(e.code())
    assert_true(e.message().length() > 0)
    assert_true(e.to_string().length() > 0)
    assert_true(e.to_json().stringify().contains(e.part()))
    assert_true(e.error_domain().has_prefix("gbz185."))
  }
  assert_eq(codes, [
    "SM-1001", "SM-1002", "SM-1003", "SM-1004", "SM-1005", "SM-1006", "SM-1007",
    "SM-1008",
  ])
}

///|
test "sm3 matches GB standard vectors" {
  assert_eq(
    @sm.sm3_hex(b"abc"),
    "66c7f0f462eeedd9d1f2d46bdc10e4e24167c4875cf2f7a2297da02b8f4ba8e0",
  )
  let abc16 = b"abcdabcdabcdabcdabcdabcdabcdabcdabcdabcdabcdabcdabcdabcdabcdabcd"
  assert_eq(
    @sm.sm3_hex(abc16),
    "debe9ff92275b8a138604889c18e5a4d6fdb70e5387e5765293dcba39c0c5732",
  )
  let digest = @sm.sm3(b"abc")
  assert_eq(digest.length(), 32)
  assert_eq(
    @wire.bytes_hex(digest),
    "66c7f0f462eeedd9d1f2d46bdc10e4e24167c4875cf2f7a2297da02b8f4ba8e0",
  )
}

///|
test "sm2 public key matches GB standard vector" {
  let sk = @mooncry.hex_to_bytes(
    "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8",
  )
  assert_eq(
    @wire.bytes_hex(@sm.sm2_public_key(sk)),
    "0409f9df311e5421a150dd7d161e4bc5c672179fad1833fc076bb08ff356f35020ccea490ce26775a52dc6ea718cc1aa600aed05fbf35e084a6632f6072da9ad13",
  )
}

///|
test "sm2 sign with fixed k matches GB standard vector" {
  let sk = @mooncry.hex_to_bytes(
    "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8",
  )
  let k = @mooncry.hex_to_bytes(
    "59276e27d506861a16680f3ad9c02dccef3cc1fa3cdbe4ce6d54b80deac1bc21",
  )
  let id = b"1234567812345678"
  let msg = b"message digest"
  let sig = @sm.sm2_sign_with_k(sk, msg, id, k)
  assert_eq(
    @wire.bytes_hex(sig),
    "f5a03b0648d2c4630eeac513e1bb81a15944da3827d5b74143ac7eaceee720b3b1b6aa29df212fd8763182bc0d421ca1bb9038fd1f7f42d4840b69c485bbc1aa",
  )
  let pk = @sm.sm2_public_key(sk)
  assert_true(@sm.sm2_verify(pk, msg, id, sig))
}

///|
test "sm2 sign round-trips with random nonce" {
  let sk = @mooncry.hex_to_bytes(
    "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8",
  )
  let pk = @sm.sm2_public_key(sk)
  let id = b"1234567812345678"
  let msg = b"round-trip message"
  let mut counter = 0
  let rand = (n : Int32) => {
    counter = counter + 1
    let out : Array[Byte] = []
    for i in 0..<n {
      out.push((counter + i * 37).to_byte())
    }
    Bytes::from_array(out)
  }
  let sig = @sm.sm2_sign(sk, msg, id, rand)
  assert_eq(sig.length(), 64)
  assert_true(@sm.sm2_verify(pk, msg, id, sig))
  let tampered = flip_byte(msg, 0)
  assert_true(!@sm.sm2_verify(pk, tampered, id, sig))
  let other_id = b"8765432187654321"
  assert_true(!@sm.sm2_verify(pk, msg, other_id, sig))
}

///|
test "sm2 rejects invalid secret keys" {
  let cases : Array[Bytes] = [
    @mooncry.hex_to_bytes(
      "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5",
    ),
    Bytes::make(32, (0).to_byte()),
    @mooncry.hex_to_bytes(
      "fffffffeffffffffffffffffffffffff7203df6b21c6052b53bbf40939d54121",
    ),
    @mooncry.hex_to_bytes(
      "fffffffeffffffffffffffffffffffff7203df6b21c6052b53bbf40939d54122",
    ),
  ]
  for sk in cases {
    let mut got = false
    try {
      let _ = @sm.sm2_public_key(sk)
      panic()
    } catch {
      InvalidKey(_) => got = true
      _ => panic()
    }
    assert_true(got)
  }
}

///|
test "sm2 rejects invalid ids" {
  let sk = @mooncry.hex_to_bytes(
    "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8",
  )
  let k = @mooncry.hex_to_bytes(
    "59276e27d506861a16680f3ad9c02dccef3cc1fa3cdbe4ce6d54b80deac1bc21",
  )
  let msg = b"m"
  let cases : Array[Bytes] = [
    Bytes::make(0, (0).to_byte()),
    Bytes::make(8192, (1).to_byte()),
  ]
  for id in cases {
    let mut got = false
    try {
      let _ = @sm.sm2_sign_with_k(sk, msg, id, k)
      panic()
    } catch {
      InvalidId(_) => got = true
      _ => panic()
    }
    assert_true(got)
  }
}

///|
test "sm2 verify rejects malformed inputs" {
  let sk = @mooncry.hex_to_bytes(
    "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8",
  )
  let pk = @sm.sm2_public_key(sk)
  let id = b"1234567812345678"
  let sig = Bytes::make(64, (1).to_byte())
  let pk64 : Array[Byte] = []
  for i in 1..<65 {
    pk64.push(pk[i])
  }
  let mut got_pk = false
  try {
    let _ = @sm.sm2_verify(Bytes::from_array(pk64), b"m", id, sig)
    panic()
  } catch {
    InvalidPublicKey(_) => got_pk = true
    _ => panic()
  }
  assert_true(got_pk)
  let pk2 = pk64
  pk2[0] = (2).to_byte()
  let mut got_prefix = false
  try {
    let _ = @sm.sm2_verify(Bytes::from_array(pk2), b"m", id, sig)
    panic()
  } catch {
    InvalidPublicKey(_) => got_prefix = true
    _ => panic()
  }
  assert_true(got_prefix)
  let sig63 : Array[Byte] = []
  for i in 0..<63 {
    sig63.push(sig[i])
  }
  let mut got_sig = false
  try {
    let _ = @sm.sm2_verify(pk, b"m", id, Bytes::from_array(sig63))
    panic()
  } catch {
    InvalidSignature(_) => got_sig = true
    _ => panic()
  }
  assert_true(got_sig)
}

///|
test "sm4 gcm round-trips and rejects tampering" {
  let key = @mooncry.hex_to_bytes("0123456789abcdeffedcba9876543210")
  let iv = @mooncry.hex_to_bytes("00112233445566778899aabb")
  let aad = b"agent-channel"
  let pt = b"gbz185 envelope payload"
  let { ciphertext, tag, } = @sm.sm4_gcm_encrypt(pt, key, iv, aad)
  assert_eq(ciphertext.length(), pt.length())
  assert_eq(tag.length(), 16)
  assert_eq(
    @wire.bytes_hex(@sm.sm4_gcm_decrypt(ciphertext, key, iv, aad, tag)),
    @wire.bytes_hex(pt),
  )
  let mut got = false
  try {
    let _ = @sm.sm4_gcm_decrypt(flip_byte(ciphertext, 5), key, iv, aad, tag)
    panic()
  } catch {
    AuthFailed(_) => got = true
    _ => panic()
  }
  assert_true(got)
  got = false
  try {
    let _ = @sm.sm4_gcm_decrypt(ciphertext, key, iv, b"other-aad", tag)
    panic()
  } catch {
    AuthFailed(_) => got = true
    _ => panic()
  }
  assert_true(got)
  got = false
  try {
    let _ = @sm.sm4_gcm_decrypt(ciphertext, flip_byte(key, 0), iv, aad, tag)
    panic()
  } catch {
    AuthFailed(_) => got = true
    _ => panic()
  }
  assert_true(got)
  got = false
  try {
    let _ = @sm.sm4_gcm_decrypt(ciphertext, key, iv, aad, flip_byte(tag, 0))
    panic()
  } catch {
    AuthFailed(_) => got = true
    _ => panic()
  }
  assert_true(got)
}

///|
test "sm4 gcm rejects bad shapes" {
  let key = @mooncry.hex_to_bytes("0123456789abcdeffedcba9876543210")
  let iv = @mooncry.hex_to_bytes("00112233445566778899aabb")
  let key15 = @mooncry.hex_to_bytes("0123456789abcdeffedcba98765432")
  let iv11 = @mooncry.hex_to_bytes("00112233445566778899aa")
  let tag15 = Bytes::make(15, (0).to_byte())
  let mut got = false
  try {
    let _ = @sm.sm4_gcm_encrypt(b"x", key15, iv, b"")
    panic()
  } catch {
    InvalidKey(_) => got = true
    _ => panic()
  }
  assert_true(got)
  got = false
  try {
    let _ = @sm.sm4_gcm_encrypt(b"x", key, iv11, b"")
    panic()
  } catch {
    InvalidIv(_) => got = true
    _ => panic()
  }
  assert_true(got)
  got = false
  try {
    let _ = @sm.sm4_gcm_decrypt(b"x", key, iv, b"", tag15)
    panic()
  } catch {
    InvalidData(_) => got = true
    _ => panic()
  }
  assert_true(got)
}

///|
test "sm4 cbc round-trips with pkcs7 padding" {
  let key = @mooncry.hex_to_bytes("0123456789abcdeffedcba9876543210")
  let iv = @mooncry.hex_to_bytes("00000000000000000000000000000000")
  let pt17 = Bytes::make(17, (7).to_byte())
  let ct = @sm.sm4_cbc_encrypt(pt17, key, iv)
  assert_eq(ct.length(), 32)
  let back = @sm.sm4_cbc_decrypt(ct, key, iv)
  assert_eq(@wire.bytes_hex(back), @wire.bytes_hex(pt17))
  let ct_empty = @sm.sm4_cbc_encrypt(b"", key, iv)
  assert_eq(ct_empty.length(), 16)
  let back_empty = @sm.sm4_cbc_decrypt(ct_empty, key, iv)
  assert_eq(back_empty.length(), 0)
  let pt32 = Bytes::make(32, (7).to_byte())
  let ct32 = @sm.sm4_cbc_encrypt(pt32, key, iv)
  assert_eq(ct32.length(), 48)
  let back32 = @sm.sm4_cbc_decrypt(ct32, key, iv)
  assert_eq(@wire.bytes_hex(back32), @wire.bytes_hex(pt32))
}

///|
test "sm4 cbc matches GB standard single-block vector" {
  let key = @mooncry.hex_to_bytes("0123456789abcdeffedcba9876543210")
  let iv = @mooncry.hex_to_bytes("00000000000000000000000000000000")
  let pt = @mooncry.hex_to_bytes("0123456789abcdeffedcba9876543210")
  let ct = @sm.sm4_cbc_encrypt(pt, key, iv)
  // 零 IV ⇒ 首密文块 = 国标单块（ECB 口径）向量
  // zero IV ⇒ first ciphertext block = the GB single-block (ECB-mode) vector
  let first : Array[Byte] = []
  for i in 0..<16 {
    first.push(ct[i])
  }
  assert_eq(
    @wire.bytes_hex(Bytes::from_array(first)),
    "681edf34d206965e86b3e94f536e4246",
  )
}

///|
test "sm4 cbc rejects tampered padding" {
  let key = @mooncry.hex_to_bytes("0123456789abcdeffedcba9876543210")
  let iv = @mooncry.hex_to_bytes("00000000000000000000000000000000")
  let pt17 = Bytes::make(17, (7).to_byte())
  let ct = @sm.sm4_cbc_encrypt(pt17, key, iv)
  // 密文末字节翻位 ⇒ 末明文字节 0x0F 被破坏，PKCS7 填充必然非法（确定性）
  // flipping the last ciphertext byte corrupts the final 0x0F pad byte deterministically
  let bad_ct = flip_byte(ct, ct.length() - 1)
  let mut got = false
  try {
    let _ = @sm.sm4_cbc_decrypt(bad_ct, key, iv)
    panic()
  } catch {
    InvalidPadding(_) => got = true
    _ => panic()
  }
  assert_true(got)
}

///|
test "sm4 cbc rejects bad pad length" {
  let key = @mooncry.hex_to_bytes("0123456789abcdeffedcba9876543210")
  let iv = @mooncry.hex_to_bytes("00000000000000000000000000000000")
  // 以 mooncry raw CBC 构造「密文 → 明文末字节为 0x00（pad 长 0）/ 0x11（pad 长 17）」的密文
  // craft raw CBC ciphertexts whose plaintext ends in 0x00 (pad length 0) / 0x11 (pad length 17)
  let zt : Array[Byte] = []
  for _ in 0..<16 {
    zt.push((0).to_byte())
  }
  let ot = zt
  ot[15] = (0x11).to_byte()
  let ct0 = @mooncry.sm4_cbc_encrypt(key, iv, Bytes::from_array(zt))
  let ct1 = @mooncry.sm4_cbc_encrypt(key, iv, Bytes::from_array(ot))
  for ct in [ct0, ct1] {
    let mut got = false
    try {
      let _ = @sm.sm4_cbc_decrypt(ct, key, iv)
      panic()
    } catch {
      InvalidPadding(_) => got = true
      _ => panic()
    }
    assert_true(got)
  }
}

///|
test "sm4 cbc rejects bad shapes" {
  let key = @mooncry.hex_to_bytes("0123456789abcdeffedcba9876543210")
  let iv = @mooncry.hex_to_bytes("00000000000000000000000000000000")
  let key15 = @mooncry.hex_to_bytes("0123456789abcdeffedcba98765432")
  let iv15 = Bytes::make(15, (0).to_byte())
  let ct15 = Bytes::make(15, (0).to_byte())
  let mut got = false
  try {
    let _ = @sm.sm4_cbc_encrypt(b"x", key15, iv)
    panic()
  } catch {
    InvalidKey(_) => got = true
    _ => panic()
  }
  assert_true(got)
  got = false
  try {
    let _ = @sm.sm4_cbc_encrypt(b"x", key, iv15)
    panic()
  } catch {
    InvalidIv(_) => got = true
    _ => panic()
  }
  assert_true(got)
  got = false
  try {
    let _ = @sm.sm4_cbc_decrypt(ct15, key, iv)
    panic()
  } catch {
    InvalidData(_) => got = true
    _ => panic()
  }
  assert_true(got)
  got = false
  try {
    let _ = @sm.sm4_cbc_decrypt(b"", key, iv)
    panic()
  } catch {
    InvalidData(_) => got = true
    _ => panic()
  }
  assert_true(got)
}

///|
test "sm2 sign: broken rng fails closed instead of aborting" {
  let sk = @mooncry.hex_to_bytes(
    "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8",
  )
  let pk = @sm.sm2_public_key(sk)
  let id = b"1234567812345678"
  let msg = b"degenerate nonce"
  // 全零随机数：8 次重抽全退化 → InvalidKey（0.12.0 及更早：底层 panic，进程 abort）
  let mut draws = 0
  let zero_rand = (_n : Int32) => {
    draws = draws + 1
    Bytes::make(32, (0).to_byte())
  }
  let mut rejected = false
  try {
    let _ = @sm.sm2_sign(sk, msg, id, zero_rand)
    panic()
  } catch {
    InvalidKey(m) => rejected = m.contains("degenerate")
    _ => panic()
  }
  assert_true(rejected)
  assert_eq(draws, 8)
  // 形状错误：非 32 字节立即失败，不消耗重抽预算
  let mut short_draws = 0
  let short_rand = (_n : Int32) => {
    short_draws = short_draws + 1
    Bytes::make(31, (1).to_byte())
  }
  let mut shape_rejected = false
  try {
    let _ = @sm.sm2_sign(sk, msg, id, short_rand)
    panic()
  } catch {
    InvalidKey(m) => shape_rejected = m.has_prefix("rand must return 32 bytes")
    _ => panic()
  }
  assert_true(shape_rejected)
  assert_eq(short_draws, 1)
  // 一次退化后恢复：重抽语义保留，签出的签名可验
  let mut calls = 0
  let flaky_rand = (_n : Int32) => {
    calls = calls + 1
    if calls == 1 {
      Bytes::make(32, (0).to_byte())
    } else {
      @mooncry.hex_to_bytes(
        "59276e27d506861a16680f3ad9c02dccef3cc1fa3cdbe4ce6d54b80deac1bc21",
      )
    }
  }
  let recovered = @sm.sm2_sign(sk, msg, id, flaky_rand)
  assert_eq(calls, 2)
  assert_true(@sm.sm2_verify(pk, msg, id, recovered))
  // 固定合法 k 时随机路径与确定性路径逐字节一致（KAT 可复现）
  let fixed_k = @mooncry.hex_to_bytes(
    "59276e27d506861a16680f3ad9c02dccef3cc1fa3cdbe4ce6d54b80deac1bc21",
  )
  let fixed_rand = (_n : Int32) => fixed_k
  assert_eq(
    @wire.bytes_hex(@sm.sm2_sign(sk, msg, id, fixed_rand)),
    @wire.bytes_hex(@sm.sm2_sign_with_k(sk, msg, id, fixed_k)),
  )
  // 上界 k = n 亦退化（≥ n 不接受），与 sign_with_k 的判据同一条
  let order_n = @mooncry.hex_to_bytes(
    "fffffffeffffffffffffffffffffffff7203df6b21c6052b53bbf40939d54122",
  )
  let bound_rand = (_n : Int32) => order_n
  let mut bound_rejected = false
  try {
    let _ = @sm.sm2_sign(sk, msg, id, bound_rand)
    panic()
  } catch {
    InvalidKey(m) => bound_rejected = m.contains("degenerate")
    _ => panic()
  }
  assert_true(bound_rejected)
}

///|
test "sm2 sign_with_k rejects out-of-range nonces and oversized ids" {
  let sk = @mooncry.hex_to_bytes(
    "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8",
  )
  let id = b"1234567812345678"
  let msg = b"nonce bounds"
  // 形状：31 字节
  let mut short = false
  try {
    let _ = @sm.sm2_sign_with_k(sk, msg, id, Bytes::make(31, (1).to_byte()))
    panic()
  } catch {
    InvalidKey(m) => short = m.contains("32 bytes")
    _ => panic()
  }
  assert_true(short)
  // 取值：全零
  let mut zero = false
  try {
    let _ = @sm.sm2_sign_with_k(sk, msg, id, Bytes::make(32, (0).to_byte()))
    panic()
  } catch {
    InvalidKey(m) => zero = m.contains("nonzero")
    _ => panic()
  }
  assert_true(zero)
  // 取值：k = n（等于曲线阶，必须拒绝）
  let order_n = @mooncry.hex_to_bytes(
    "fffffffeffffffffffffffffffffffff7203df6b21c6052b53bbf40939d54122",
  )
  let mut at_order = false
  try {
    let _ = @sm.sm2_sign_with_k(sk, msg, id, order_n)
    panic()
  } catch {
    InvalidKey(m) => at_order = m.contains("[1, n-1]")
    _ => panic()
  }
  assert_true(at_order)
  // 身份 ID 上界：8191 合法 / 8192 越界（ENTL 双字节编码上限）
  let id_max = Bytes::make(8191, (0x41).to_byte())
  let at_limit = @sm.sm2_sign_with_k(
    sk,
    msg,
    id_max,
    @mooncry.hex_to_bytes(
      "59276e27d506861a16680f3ad9c02dccef3cc1fa3cdbe4ce6d54b80deac1bc21",
    ),
  )
  assert_eq(at_limit.length(), 64)
  let id_over = Bytes::make(8192, (0x41).to_byte())
  let mut over = false
  try {
    let _ = @sm.sm2_sign_with_k(
      sk,
      msg,
      id_over,
      @mooncry.hex_to_bytes(
        "59276e27d506861a16680f3ad9c02dccef3cc1fa3cdbe4ce6d54b80deac1bc21",
      ),
    )
    panic()
  } catch {
    InvalidId(m) => over = m.contains("8191")
    _ => panic()
  }
  assert_true(over)
}

///|
test "sm2 verify rejects compressed and hybrid public-key encodings" {
  let sk = @mooncry.hex_to_bytes(
    "3945208f7b2144b13f36e38ac6d39f95889393692860b51a42fb81ef4df7c5b8",
  )
  let pk = @sm.sm2_public_key(sk)
  let id = b"1234567812345678"
  let msg = b"pk encoding"
  let sig = @sm.sm2_sign_with_k(
    sk,
    msg,
    id,
    @mooncry.hex_to_bytes(
      "59276e27d506861a16680f3ad9c02dccef3cc1fa3cdbe4ce6d54b80deac1bc21",
    ),
  )
  assert_true(@sm.sm2_verify(pk, msg, id, sig))
  // 压缩/混合编码虽然也是 SM2 的合法写法，但本包只接受未压缩 65 字节（0x04 前缀），
  // 必须显式拒绝而不是「验不过就返回 false」——形状错误与签名错误要能区分。
  for prefix in [0x02, 0x03, 0x06, 0x07, 0x00] {
    let bad : Array[Byte] = [prefix.to_byte()]
    for i in 1..<pk.length() {
      bad.push(pk[i])
    }
    let mut rejected = false
    try {
      let _ = @sm.sm2_verify(Bytes::from_array(bad), msg, id, sig)
      panic()
    } catch {
      InvalidPublicKey(m) => rejected = m.contains("0x04")
      _ => panic()
    }
    assert_true(rejected)
  }
}

///|
test "sm4 decryptors reject wrong key and iv shapes before touching data" {
  let key = Bytes::make(16, (0x11).to_byte())
  let key15 = Bytes::make(15, (0x11).to_byte())
  let key17 = Bytes::make(17, (0x11).to_byte())
  let iv12 = Bytes::make(12, (0x22).to_byte())
  let iv11 = Bytes::make(11, (0x22).to_byte())
  let iv16 = Bytes::make(16, (0x22).to_byte())
  let iv15 = Bytes::make(15, (0x22).to_byte())
  let tag = Bytes::make(16, (0x33).to_byte())
  let ct = Bytes::make(16, (0x44).to_byte())
  // GCM：key 形状
  let mut got = false
  try {
    let _ = @sm.sm4_gcm_decrypt(ct, key15, iv12, b"", tag)
    panic()
  } catch {
    InvalidKey(_) => got = true
    _ => panic()
  }
  assert_true(got)
  // GCM：iv 形状
  got = false
  try {
    let _ = @sm.sm4_gcm_decrypt(ct, key, iv11, b"", tag)
    panic()
  } catch {
    InvalidIv(_) => got = true
    _ => panic()
  }
  assert_true(got)
  // CBC：key 形状（短/长两侧）
  for bad_key in [key15, key17] {
    got = false
    try {
      let _ = @sm.sm4_cbc_decrypt(ct, bad_key, iv16)
      panic()
    } catch {
      InvalidKey(_) => got = true
      _ => panic()
    }
    assert_true(got)
  }
  // CBC：iv 形状
  got = false
  try {
    let _ = @sm.sm4_cbc_decrypt(ct, key, iv15)
    panic()
  } catch {
    InvalidIv(_) => got = true
    _ => panic()
  }
  assert_true(got)
  // 正向对照：形状正确时同一组参数能走通（key/iv 校验不是「一律拒绝」）
  let enc = @sm.sm4_gcm_encrypt(b"payload", key, iv12, b"aad")
  assert_eq(
    @sm.sm4_gcm_decrypt(enc.ciphertext, key, iv12, b"aad", enc.tag),
    b"payload",
  )
  let cbc = @sm.sm4_cbc_encrypt(b"payload", key, iv16)
  assert_eq(@sm.sm4_cbc_decrypt(cbc, key, iv16), b"payload")
}
