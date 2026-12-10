// TLS 回环 E2E 的支撑代码（0.7.2）：用 mooncred 生成自签证书 PEM 并起本地 TLS 服务端，
// 供 tls_loopback_test.mbt 驱动 transport_async 的 TlsTcpChannel
// 走真实握手 + NDJSON 往返 + 对端证书指纹，覆盖此前 0 命中的 async TLS 路径。

///|
/// 每个用例用独立文件名：`moon test` 会并行跑同一文件的多个用例，
/// 共用一套 PEM 会出现「一个用例正在写、另一个用例正在读」的截断竞态
/// （读方握手失败 → 对端永久等握手），CI 上表现为整条 job 挂住。
pub fn lo_cert(tag : String) -> String {
  "tls_lo_\{tag}_cert.pem"
}

///|
pub fn lo_key(tag : String) -> String {
  "tls_lo_\{tag}_key.pem"
}

///|
/// 回环测试用的信任策略（自签证书 → 不校验链，只验指纹）。
pub let lo_trust : @tls.TrustedRoot = NoVerification

///|
/// 生成确定性的 P-256 自签证书（CN=localhost），写成 PEM 供 @tls 服务端使用。
pub async fn lo_keypair(tag : String) -> Unit {
  let seed = @utf8.encode("gbz185-tls-loopback-seed-0123456789abcdef0123456789")
  let sk = @ecdsa.PrivateKey::generate(@moonseed.Replay::new(seed)) catch {
    _ => panic()
  }
  let key : @x509.PrivateKey = Ec(sk)
  let der = @x509.self_signed(
    key~,
    cn="localhost",
    serial=b"\x02",
    not_before=1700000000L,
    not_after=2000000000L,
  ) catch {
    _ => panic()
  }
  let key_pem = key.pkcs8_pem() catch { _ => panic() }
  @fs.write_file(lo_key(tag), @utf8.encode(key_pem)) catch {
    _ => panic()
  }
  @fs.write_file(lo_cert(tag), @utf8.encode(@x509.pem_wrap(der))) catch {
    _ => panic()
  }
}

///|
/// 一个可复用的信封。
pub fn lo_env() -> @aip.AipEnvelope raise @aip.AipError {
  let node = @discovery.AgentNode::from_frontmatter(
    "urn:agent:tls",
    "TLS",
    Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(node)
  @aip.AipProtocol::dispatch(proto, Event, "urn:agent:group:g", "pong")
}

///|
/// 起一个回环 TCP 监听，返回 (server, "127.0.0.1:port")。
pub async fn lo_listen() -> (@socket.TcpServer, String) {
  let server = @socket.TcpServer::TcpServer(
    @socket.Addr::parse("127.0.0.1:0"),
    reuse_addr=true,
  ) catch {
    _ => panic()
  }
  (server, "127.0.0.1:" + server.addr.port().to_string())
}
