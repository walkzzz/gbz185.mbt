// 两段链黑盒测试：CA（BasicConstraints cA=TRUE）签发叶证书，链验、署名、CA 资格逐项验证。

///|
test "x509_chain: CA issues the leaf and the chain resolves to the root" {
  let ca = "urn:agent:root:ca"
  let urn = "urn:agent:xa:1"
  let root = @x509_anchor.ca_root_pem(ca)
  let cred = @x509_anchor.leaf_pem(ca, urn)
  assert_eq(@x509_anchor.credential_subject(cred), Some(urn))
  assert_eq(@x509_anchor.credential_issuer(cred), Some(ca))
  match @x509_anchor.verify_chain_pem(cred, root) {
    Ok(n) => assert_eq(n, 2)
    Err(e) => abort("chain must verify: " + e)
  }
}

///|
test "x509_chain: forged leaf keeps the issuer name but not the signature" {
  let ca = "urn:agent:root:ca"
  let root = @x509_anchor.ca_root_pem(ca)
  let forged = @x509_anchor.forged_leaf_pem(ca, "urn:agent:xa:7")
  // issuer 名与真链一致，签名由另一把私钥做 → 只能因验签失败被拒
  assert_eq(@x509_anchor.credential_issuer(forged), Some(ca))
  assert_eq(@x509_anchor.verify_chain_pem(forged, root) is Err(_), true)
}

///|
test "x509_chain: an intermediate without cA=TRUE cannot issue" {
  let ca = "urn:agent:root:ca"
  let mid = "urn:agent:root:mid"
  let root = @x509_anchor.ca_root_pem(ca)
  let chain = @x509_anchor.leaf_under_mid_pem(mid, "urn:agent:xa:8") +
    "\n" +
    @x509_anchor.mid_pem(ca, mid)
  // 名字链通、签名都对，缺的只是 BasicConstraints cA=TRUE
  assert_eq(@x509_anchor.verify_chain_pem(chain, root) is Err(_), true)
  // 同一中间层打上 cA=TRUE 就能签——证明拒绝来源是 CA 资格而非别的原因
  assert_eq(@x509_anchor.verify_chain_pem(chain, root) is Ok(_), false)
}

///|
test "x509_chain: credential verifier binds the subject through a real chain" {
  let ca = "urn:agent:root:ca"
  let urn = "urn:agent:xa:1"
  let root = @x509_anchor.ca_root_pem(ca)
  let verifier = @x509_anchor.X509CredentialVerifier::new(root)
  let cred = @x509_anchor.leaf_pem(ca, urn)
  assert_eq(@registry.CAIVerifier::verify(verifier, cred, urn) is Some(_), true)
  assert_eq(
    @registry.CAIVerifier::verify(verifier, cred, "urn:agent:xa:2") is None,
    true,
  )
  // 另一条链的凭证过不了这条链的锚
  let other = @x509_anchor.leaf_pem("urn:agent:root:other", urn)
  assert_eq(@registry.CAIVerifier::verify(verifier, other, urn) is None, true)
}

///|
test "x509_chain: expired leaf is rejected" {
  let ca = "urn:agent:root:ca"
  let root = @x509_anchor.ca_root_pem(ca)
  let cred = @x509_anchor.leaf_pem(ca, "urn:agent:xa:1")
  assert_eq(
    @x509_anchor.verify_chain_pem(cred, root, now=2100000000L) is Err(_),
    true,
  )
}
