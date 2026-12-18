// GB/T 32918 SM2 椭圆曲线公钥密码：公钥推导 / 签名 / 验签
// （薄包装 mooncry 原语；前置边界校验防 abort，确定性 K 走 sign_with_k 供 KAT 复现）
// GB/T 32918 SM2 elliptic-curve cryptography: public-key derivation / sign / verify
// (thin wrapper over mooncry; pre-validation prevents aborts, deterministic K via sign_with_k for KAT replay)

///|
/// SM2 曲线阶 n-1：私钥大端字典序上界（d ∈ [1, n-2]，GB/T 32918 约定）
/// Curve order n-1: big-endian lexicographic upper bound for secret keys (d ∈ [1, n-2] per GB/T 32918).
let sm2_sk_max : Bytes = @mooncry.hex_to_bytes(
  "fffffffeffffffffffffffffffffffff7203df6b21c6052b53bbf40939d54121",
)

///|
/// SM2 曲线阶 n：签名随机数大端字典序上界（k ∈ [1, n-1]）
/// Curve order n: big-endian lexicographic upper bound for signing nonces (k ∈ [1, n-1]).
let sm2_k_max : Bytes = @mooncry.hex_to_bytes(
  "fffffffeffffffffffffffffffffffff7203df6b21c6052b53bbf40939d54122",
)

///|
/// 随机数重抽上界：退化 k（全零或 ≥ n）概率约 2^-128，重抽 8 次仍退化视为随机源失效
/// Redraw bound: a degenerate k (all-zero or ≥ n) has probability ≈ 2^-128; 8 draws still
/// failing means the RNG is broken, so the call fails closed instead of looping.
let sm2_k_draws : Int32 = 8

///|
/// 字节串是否非全零
/// Whether a byte string is not all-zero.
fn bytes_nonzero(b : Bytes) -> Bool {
  for i in 0..<b.length() {
    if b[i].to_int() != 0 {
      return true
    }
  }
  false
}

///|
/// 大端字典序比较 a < b
/// Big-endian lexicographic a < b.
fn bytes_lt(a : Bytes, b : Bytes) -> Bool {
  if a.length() != b.length() {
    return a.length() < b.length()
  }
  for i in 0..<a.length() {
    let x = a[i].to_int()
    let y = b[i].to_int()
    if x != y {
      return x < y
    }
  }
  false
}

///|
/// 私钥校验：32 字节、非零、d ∈ [1, n-2]
/// Secret-key check: 32 bytes, nonzero, d ∈ [1, n-2].
fn check_sm2_sk(sk : Bytes) -> Unit raise SmError {
  guard sk.length() == 32 else { raise InvalidKey("sk must be 32 bytes") }
  guard bytes_nonzero(sk) else { raise InvalidKey("sk must be nonzero") }
  guard bytes_lt(sk, sm2_sk_max) else {
    raise InvalidKey("sk out of range [1, n-2]")
  }
}

///|
/// 身份 ID 校验：1..8191 字节（ENTL 双字节编码上限；对齐 mooncry 的验签契约）
/// Signer ID check: 1..8191 bytes (two-byte ENTL encoding limit; aligned with mooncry's verify contract).
fn check_sm2_id(id : Bytes) -> Unit raise SmError {
  guard id.length() >= 1 && id.length() <= 8191 else {
    raise InvalidId("id must be 1..8191 bytes")
  }
}

///|
/// 由 32 字节私钥 d 推导 SM2 公钥（未压缩 65 字节：0x04 || x || y）
/// Derive the SM2 public key (uncompressed, 65 bytes: 0x04 || x || y) from a 32-byte secret key d.
pub fn sm2_public_key(sk : Bytes) -> Bytes raise SmError {
  check_sm2_sk(sk)
  @mooncry.sm2_public_key(sk)
}

///|

///|
/// SM2 签名（GB/T 32918：ZA = H(ENTL || ID || a || b || G || Px || Py)，e = H(ZA || M)）。
/// rand(32) 每次调用须返回独立均匀的 32 字节随机数（nonce k）；同一密钥下 k 复用会泄露私钥。
/// 随机源形状错误（非 32 字节）立即 InvalidKey；取值退化（全零或 ≥ n）最多重抽
/// `sm2_k_draws` 次，仍退化则 InvalidKey —— 不交给底层触发 panic（0.13.0）。
/// SM2 sign (GB/T 32918). rand(32) must return a fresh uniform 32-byte nonce per call;
/// reusing k under the same key leaks the secret key. A wrong-shaped nonce is rejected at
/// once; a degenerate value (all-zero or ≥ n) is redrawn at most `sm2_k_draws` times and
/// then rejected, so a broken RNG yields `InvalidKey` instead of a panic (0.13.0).
pub fn sm2_sign(
  sk : Bytes,
  msg : Bytes,
  id : Bytes,
  rand : (Int32) -> Bytes,
) -> Bytes raise SmError {
  check_sm2_sk(sk)
  check_sm2_id(id)
  for _ in 0..<sm2_k_draws {
    let k = rand(32)
    guard k.length() == 32 else {
      raise InvalidKey("rand must return 32 bytes")
    }
    if bytes_nonzero(k) && bytes_lt(k, sm2_k_max) {
      return @mooncry.sm2_sign_with_k(sk, msg, id, k)
    }
  }
  raise InvalidKey("rand produced only degenerate nonces")
}

///|
/// SM2 确定性签名：显式 nonce k ∈ [1, n-1]（国标/KAT 复现用）
/// SM2 sign with an explicit nonce k ∈ [1, n-1] (GB standard / KAT replay).
pub fn sm2_sign_with_k(
  sk : Bytes,
  msg : Bytes,
  id : Bytes,
  k : Bytes,
) -> Bytes raise SmError {
  check_sm2_sk(sk)
  check_sm2_id(id)
  guard k.length() == 32 else { raise InvalidKey("k must be 32 bytes") }
  guard bytes_nonzero(k) else { raise InvalidKey("k must be nonzero") }
  guard bytes_lt(k, sm2_k_max) else {
    raise InvalidKey("k out of range [1, n-1]")
  }
  @mooncry.sm2_sign_with_k(sk, msg, id, k)
}

///|
/// SM2 验签：输入形状错误 → raise；签名无效或点不在曲线上 → false（不 abort）
/// SM2 verify: malformed input shapes → raise; invalid signature or off-curve point → false (never aborts).
pub fn sm2_verify(
  pk : Bytes,
  msg : Bytes,
  id : Bytes,
  sig : Bytes,
) -> Bool raise SmError {
  guard pk.length() == 65 else { raise InvalidPublicKey("pk must be 65 bytes") }
  guard pk[0].to_int() == 4 else {
    raise InvalidPublicKey("pk must be uncompressed (0x04 prefix)")
  }
  guard sig.length() == 64 else {
    raise InvalidSignature("sig must be 64 bytes")
  }
  check_sm2_id(id)
  @mooncry.sm2_verify(pk, msg, id, sig)
}
