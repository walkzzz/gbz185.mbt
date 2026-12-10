// TLS 回环 E2E（黑盒测试）：驱动 transport_async 的 TlsTcpChannel 做真实握手 +
// NDJSON 往返 + 对端证书指纹，覆盖此前 0 命中的 async TLS 路径。
// 服务端侧：非 Windows 用 openssl 后端（PEM 私钥 + 证书）；Windows 用 schannel 后端，
// 只接受 PKCS#12（pfx_file），本仓不落盘私钥容器，故 Windows 上跳过握手用例，
// 仅跑连接失败/地址解析两条错误路径（三平台 CI：ubuntu+macos 覆盖握手，windows 覆盖错误分支）。

///|
/// 起本地 TLS 服务端（openssl 后端：PEM）。
/// `Tls::server_from_pair` 在 moonbitlang/async 里标了 `#internal`（"do not use, for internal
/// testing only"）：该版本没有公开的服务端构造入口，而覆盖客户端的握手路径必须有对端，
/// 故此处仅用于测试，并显式压掉 alert_internal。
#warnings("-alert_internal")
#cfg(not(platform="windows"))
async fn tls_serve(tcp : @socket.Tcp) -> @tls.Tls {
  @tls.Tls::server_from_pair(
    tcp,
    tcp,
    private_key_file=@tls_loopback.lo_key,
    private_key_type=PEM,
    certificate_file=@tls_loopback.lo_cert,
    certificate_type=PEM,
  )
}

///|
/// 回环握手 + 一帧往返 + 指纹。
#cfg(not(platform="windows"))
async test "tls: 回环握手 + send_env/recv_env + 对端证书指纹" {
  @tls_loopback.lo_keypair()
  @async.with_task_group(async fn(tg) {
    let (server, addr) = @tls_loopback.lo_listen()
    tg.spawn_bg(async fn() {
      let (tcp, _peer) = server.accept() catch { _ => return }
      let tls = tls_serve(tcp) catch {
        _ => {
          server.close()
          return
        }
      }
      match tls.read_until("\n") {
        Some(line) => tls.write(line) catch { _ => () }
        None => ()
      }
      // 必须 shutdown 才能把写缓冲刷成 close_notify；直接 close 会丢最后一帧
      tls.shutdown() catch {
        _ => ()
      }
      tls.close()
      server.close()
    })
    let ch = @transport_async.TlsTcpChannel::connect_tls(
      addr,
      host="localhost",
      trust=@tls_loopback.lo_trust,
    ) catch {
      _ => panic()
    }
    let env = @tls_loopback.lo_env() catch { _ => panic() }
    @transport_async.TlsTcpChannel::send_env(ch, env) catch {
      _ => panic()
    }
    let back = @transport_async.TlsTcpChannel::recv_env(ch) catch {
      _ => panic()
    }
    match back {
      Some(got) => assert_eq(got, env)
      None => fail("expected an echoed envelope over TLS")
    }
    let fp = @transport_async.TlsTcpChannel::peer_cert_fingerprint(ch) catch {
      _ => panic()
    }
    match fp {
      Some(hex) => assert_eq(hex.length(), 64)
      None => fail("expected a peer certificate fingerprint")
    }
    @transport_async.TlsTcpChannel::shutdown(ch)
  })
}

///|
/// 连不上的端口 → ConnectionClosed（全平台）。
async test "tls: 连不上的端口得到 ConnectionClosed" {
  let got = try {
    let _ = @transport_async.TlsTcpChannel::connect_tls(
      "127.0.0.1:1",
      host="localhost",
      trust=@tls_loopback.lo_trust,
    )
    "connected"
  } catch {
    ConnectionClosed(_) => "connection-closed"
    _ => "other"
  }
  assert_eq(got, "connection-closed")
}

///|
/// 地址解析失败 → AddrInvalid（全平台）。
async test "tls: 非法地址得到 AddrInvalid" {
  let got = try {
    let _ = @transport_async.TlsTcpChannel::connect_tls(
      "not-an-addr",
      host="localhost",
      trust=@tls_loopback.lo_trust,
    )
    "connected"
  } catch {
    AddrInvalid(_) => "addr-invalid"
    _ => "other"
  }
  assert_eq(got, "addr-invalid")
}
