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
async fn tls_serve(tcp : @socket.Tcp, tag : String) -> @tls.Tls {
  @tls.Tls::server_from_pair(
    tcp,
    tcp,
    private_key_file=@tls_loopback.lo_key(tag),
    private_key_type=PEM,
    certificate_file=@tls_loopback.lo_cert(tag),
    certificate_type=PEM,
  )
}

///|
/// 回环握手 + 一帧往返 + 指纹。
#cfg(not(platform="windows"))
async test "tls: 回环握手 + send_env/recv_env + 对端证书指纹" {
  @tls_loopback.lo_keypair("rt")
  @async.with_task_group(async fn(tg) {
    let (server, addr) = @tls_loopback.lo_listen()
    tg.spawn_bg(async fn() {
      let (tcp, _peer) = server.accept() catch { _ => return }
      let tls = tls_serve(tcp, "rt") catch {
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
    // 客户端握手加硬超时：对端契约被破坏时失败而不是把 CI 挂住
    let ch = @async.with_timeout(8000, async fn() {
      @transport_async.TlsTcpChannel::connect_tls(
        addr,
        host="localhost",
        trust=@tls_loopback.lo_trust,
      )
    }) catch {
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

///|
/// 对端不是 TLS（纯 TCP 回一行 HTTP 错误再关）：握手阶段失败 → ConnectionClosed。
/// 全平台——服务端不需要证书，Windows 的 schannel 客户端同样会走这条错误路径。
async test "tls: 对端不是 TLS 时握手失败" {
  @async.with_task_group(async fn(tg) {
    let (server, addr) = @tls_loopback.lo_listen()
    tg.spawn_bg(async fn() {
      let (tcp, _peer) = server.accept() catch { _ => return }
      tcp.write("HTTP/1.1 400 Bad Request\r\n\r\n") catch {
        _ => ()
      }
      tcp.close()
      server.close()
    })
    let got = try {
      let _ = @transport_async.TlsTcpChannel::connect_tls(
        addr,
        host="localhost",
        trust=@tls_loopback.lo_trust,
      )
      "connected"
    } catch {
      ConnectionClosed(_) => "connection-closed"
      _ => "other"
    }
    assert_eq(got, "connection-closed")
  })
}

///|
/// 对端握手后不发帧就硬关（不发 close_notify）：
/// `recv_env` 收敛为 None 或被 RST 打断成 ConnectionClosed；
/// 之后 `send_env` 必须报错而不是静默成功；`shutdown` 在已 EOF 的通道上会抛、
/// wrapper 要吃掉，`close` 幂等——这条把 mtls 的写失败/读收敛/关闭三条错误臂一起压住。
#cfg(not(platform="windows"))
async test "tls: 对端握手后直接关闭" {
  @tls_loopback.lo_keypair("pc")
  @async.with_task_group(async fn(tg) {
    let (server, addr) = @tls_loopback.lo_listen()
    tg.spawn_bg(async fn() {
      let (tcp, _peer) = server.accept() catch { _ => return }
      let tls = tls_serve(tcp, "pc") catch {
        _ => {
          server.close()
          return
        }
      }
      // 不读、不写、不发 close_notify，直接硬关（Tls::close 只释放 SSL/CTX，
      // 底层 Tcp 必须自己关，否则对端读不到 EOF 会一直挂着）
      tls.close()
      tcp.close()
      server.close()
    })
    // 客户端握手加硬超时：对端契约被破坏时失败而不是把 CI 挂住
    let ch = @async.with_timeout(8000, async fn() {
      @transport_async.TlsTcpChannel::connect_tls(
        addr,
        host="localhost",
        trust=@tls_loopback.lo_trust,
      )
    }) catch {
      _ => panic()
    }
    let env = @tls_loopback.lo_env() catch { _ => panic() }
    let read_outcome = try {
      match @transport_async.TlsTcpChannel::recv_env(ch) {
        Some(_) => "frame"
        None => "eof"
      }
    } catch {
      ConnectionClosed(_) => "closed"
      _ => "other"
    }
    // 干净 EOF 或 RST 都算"对端已断"，但不允许 panic 或读到伪帧
    assert_true(read_outcome == "eof" || read_outcome == "closed")
    // 对端已断：再写必须收敛为 ConnectionClosed，不能静默成功
    let write_after = try {
      @transport_async.TlsTcpChannel::send_env(ch, env)
      "ok"
    } catch {
      ConnectionClosed(_) => "closed"
      _ => "other"
    }
    assert_eq(write_after, "closed")
    // 收尾：shutdown 在 EOF/RST 之后会抛，wrapper 内部吃掉；close 幂等
    @transport_async.TlsTcpChannel::shutdown(ch)
    @transport_async.TlsTcpChannel::close(ch)
  })
}

///|
/// 对端收了帧却一直不读、随后硬关：客户端必须先写成功，再在关闭后收敛为
/// 「对端已关」（Linux 实测为干净 EOF；RST 依赖内核丢弃未读数据的时机，不可稳定构造），
/// 断言只要求不挂住、不读到伪帧。
#cfg(not(platform="windows"))
async test "tls: 对端不读就硬关" {
  @tls_loopback.lo_keypair("nr")
  @async.with_task_group(async fn(tg) {
    let (server, addr) = @tls_loopback.lo_listen()
    tg.spawn_bg(async fn() {
      let (tcp, _peer) = server.accept() catch { _ => return }
      let tls = tls_serve(tcp, "nr") catch {
        _ => {
          server.close()
          return
        }
      }
      // 给客户端留出写帧的窗口，但全程不读；关闭时对端只看得到"对端已断"
      @async.sleep(300)
      tls.close()
      tcp.close()
      server.close()
    })
    // 客户端握手加硬超时：对端契约被破坏时失败而不是把 CI 挂住
    let ch = @async.with_timeout(8000, async fn() {
      @transport_async.TlsTcpChannel::connect_tls(
        addr,
        host="localhost",
        trust=@tls_loopback.lo_trust,
      )
    }) catch {
      _ => panic()
    }
    let env = @tls_loopback.lo_env() catch { _ => panic() }
    let wrote = try {
      @transport_async.TlsTcpChannel::send_env(ch, env)
      "ok"
    } catch {
      ConnectionClosed(_) => "closed"
      _ => "other"
    }
    assert_eq(wrote, "ok")
    let read_outcome = try {
      match @transport_async.TlsTcpChannel::recv_env(ch) {
        Some(_) => "frame"
        None => "eof"
      }
    } catch {
      ConnectionClosed(_) => "closed"
      _ => "other"
    }
    // RST 断 → "closed"；个别平台按 FIN 处理 → "eof"。两者都不允许读到伪帧
    assert_true(read_outcome == "closed" || read_outcome == "eof")
    @transport_async.TlsTcpChannel::close(ch)
  })
}
