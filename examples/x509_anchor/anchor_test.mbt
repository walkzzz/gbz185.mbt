// 黑盒测试：只经由 examples/x509_anchor 的公开 API 验证证书链与信任锚接线（path = 叶证书 + 根锚）。

///|
test "x509: 自签根证书在自身锚下验链通过，过期后拒绝" {
  let cn = "urn:agent:root:ca"
  let der = @x509_anchor.ca_der(cn)
  assert_true(der.length() > 200)
  assert_eq(@x509_anchor.verify_chain(der, der) is Ok(_), true)
  assert_eq(
    @x509_anchor.verify_chain(der, der, now=2100000000L) is Err(_),
    true,
  )
}

///|
test "x509 结论接入信任锚：证书 CN 命中即放行，未命中即 UntrustedIssuer" {
  let (path_len, ok, denied) = @x509_anchor.demo_run()
  assert_eq(path_len, 2)
  assert_true(ok)
  assert_true(denied)
}
