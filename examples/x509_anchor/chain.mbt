// CA → 叶 两段链的最小构造。
//
// `moonbitstack/mooncred@0.9.0` 的 `x509::self_signed` 只签发「issuer = subject」的自签证书，
// 没有「用 CA 私钥签叶证书」的 API；但它的构造原语（`common_name` / `signature_algorithm` /
// `signature_value` / `Spki::encode` / `Exts::encode`）与 `mooncrypt/asn1` 的 DER 编码都是公开的，
// 因此叶证书可以按 RFC 5280 §4.1 手工组 TBS 再交给 CA 私钥签。
//
// Two-level chain built from public primitives: a CA certificate carrying BasicConstraints
// cA=TRUE, and a leaf whose TBS names the CA as issuer and is signed by the CA key.

///|
/// 叶证书用的确定性私钥（与 CA 种子不同，可复现；不可用于生产）。
fn leaf_key() -> @x509.PrivateKey {
  let seed = @utf8.encode(
    "gbz185-x509-leaf-demo-seed-0123456789abcdef0123456789abcdef-",
  )
  let sk = @ecdsa.PrivateKey::generate(@moonseed.Replay::new(seed)) catch {
    _ => panic()
  }
  Ec(sk)
}

///|
/// 冒用者私钥：用它签出「issuer 名正确、签名不对」的叶证书。
fn rogue_key() -> @x509.PrivateKey {
  let seed = @utf8.encode(
    "gbz185-x509-rogue-demo-seed-0123456789abcdef0123456789abcdef",
  )
  let sk = @ecdsa.PrivateKey::generate(@moonseed.Replay::new(seed)) catch {
    _ => panic()
  }
  Ec(sk)
}

///|
/// 两位补零。
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0" + n.to_string()
  } else {
    n.to_string()
  }
}

///|
/// epoch 秒 → X.509 UTCTime（`YYMMDDHHMMSSZ`，RFC 5280 §4.1.2.5.1）。
fn utc_stamp(epoch : Int64) -> String {
  let days : Int32 = (epoch / 86400L).to_int()
  let rem : Int32 = (epoch % 86400L).to_int()
  // civil_from_days（Hinnant），2023–2033 范围内 days > 0
  let z = days + 719468
  let era = z / 146097
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let d = doy - (153 * mp + 2) / 5 + 1
  let m = mp + (if mp < 10 { 3 } else { -9 })
  let y = yoe + era * 400 + (if m <= 2 { 1 } else { 0 })
  let hh = rem / 3600
  let mm = rem % 3600 / 60
  let ss = rem % 60
  pad2(y % 100) + pad2(m) + pad2(d) + pad2(hh) + pad2(mm) + pad2(ss) + "Z"
}

///|
/// 证书有效期区间（与 `ca_key` 的示例体一致：2023-11-14 → 2033-05-18）。
let not_before_epoch : Int64 = 1700000000L

///|
let not_after_epoch : Int64 = 2000000000L

///|
/// CA 根证书 DER：自签，且带 BasicConstraints `cA=TRUE`。
///
/// `cA=TRUE` 不是为了「根当锚」这一步——mooncred 的链验对**锚**不做 CA 资格检查
/// （RFC 5280 的信任锚本就不要求是 CA 证书，实测无 exts 的自签根照样能当锚），
/// 而是为了让这张证书符合「签发者必须是 CA」的规范语义，并在它被当作**中间层**时合格：
/// 缺 `cA=TRUE` 的中间层会被 `Authority` 拒绝，见 `chain_test.mbt`。
pub fn ca_root_der(ca_cn : String) -> Bytes {
  let exts : @x509.Exts = @x509.Exts::{
    san: [],
    ca: true,
    path_len: None,
    key_usage: None,
    eku: None,
    ski: None,
    aki: None,
    constraints: None,
    unknown_critical: [],
  }
  @x509.self_signed(
    key=ca_key(),
    cn=ca_cn,
    serial=b"\x01",
    not_before=not_before_epoch,
    not_after=not_after_epoch,
    exts~,
  ) catch {
    _ => panic()
  }
}

///|
/// CA 根证书 PEM。
pub fn ca_root_pem(ca_cn : String) -> String {
  @x509.pem_wrap(ca_root_der(ca_cn), label="CERTIFICATE")
}

///|
/// 用 `sign_key` 对「issuer = issuer_cn、subject = subject_cn、公钥 = leaf_key」的证书签名。
fn issued_der(
  sign_key : @x509.PrivateKey,
  issuer_cn : String,
  subject_cn : String,
  leaf : @x509.PrivateKey,
) -> Bytes {
  let alg = @x509.signature_algorithm(sign_key) catch { _ => panic() }
  let tbs = @asn1.sequence([
    @asn1.explicit(0, @asn1.integer(b"\x02")),
    @asn1.integer(b"\x02"),
    alg,
    @x509.common_name(issuer_cn),
    @asn1.sequence([
      @asn1.utc_time(utc_stamp(not_before_epoch)),
      @asn1.utc_time(utc_stamp(not_after_epoch)),
    ]),
    @x509.common_name(subject_cn),
    @x509.Spki::encode(leaf.public()),
  ])
  let sig = @x509.signature_value(sign_key, tbs) catch { _ => panic() }
  @asn1.sequence([tbs, alg, @asn1.bit_string(sig)])
}

///|
/// 叶证书 DER：由 CA 私钥签发，issuer = `ca_cn`，subject = `subject_cn`。
pub fn leaf_der(ca_cn : String, subject_cn : String) -> Bytes {
  issued_der(ca_key(), ca_cn, subject_cn, leaf_key())
}

///|
/// 叶证书 PEM。
pub fn leaf_pem(ca_cn : String, subject_cn : String) -> String {
  @x509.pem_wrap(leaf_der(ca_cn, subject_cn), label="CERTIFICATE")
}

///|
/// 冒用叶证书：issuer 名写的是 `ca_cn`，但签名由另一把私钥做——验签必须失败。
pub fn forged_leaf_pem(ca_cn : String, subject_cn : String) -> String {
  @x509.pem_wrap(
    issued_der(rogue_key(), ca_cn, subject_cn, leaf_key()),
    label="CERTIFICATE",
  )
}

///|
/// 中间层私钥：与 CA、叶、冒用者三把都不同。
fn mid_key() -> @x509.PrivateKey {
  let seed = @utf8.encode(
    "gbz185-x509-mid-demo-seed-0123456789abcdef0123456789abcdef11",
  )
  let sk = @ecdsa.PrivateKey::generate(@moonseed.Replay::new(seed)) catch {
    _ => panic()
  }
  Ec(sk)
}

///|
/// 中间证书 PEM：由 CA 私钥签发，但**不带** BasicConstraints cA=TRUE。
/// 这条是真负例：名字与签名都对，缺的只是「它有权签发」。
pub fn mid_pem(ca_cn : String, mid_cn : String) -> String {
  @x509.pem_wrap(
    issued_der(ca_key(), ca_cn, mid_cn, mid_key()),
    label="CERTIFICATE",
  )
}

///|
/// 被非 CA 中间层签出的叶证书 PEM。
pub fn leaf_under_mid_pem(mid_cn : String, subject_cn : String) -> String {
  @x509.pem_wrap(
    issued_der(mid_key(), mid_cn, subject_cn, leaf_key()),
    label="CERTIFICATE",
  )
}
