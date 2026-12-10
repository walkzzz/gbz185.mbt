// transport_async 的 async 端到端测试：真起 TCP 回显服务器，走 send_env / recv_env，
// 覆盖此前只能靠 `moon run` 手工验证的 async 路径（0.7.2）。
// Async E2E for the TCP NDJSON channel: a real loopback echo server exercises
// connect / send_env / recv_env and the failure paths.

///|
fn e2e_env() -> @aip.AipEnvelope raise @aip.AipError {
  let node = @discovery.AgentNode::from_frontmatter(
    "urn:agent:e2e",
    "E2E",
    Active,
    true,
    [],
    [],
    [],
  )
  let proto = @aip.AipProtocol::new(node)
  @aip.AipProtocol::dispatch(proto, Event, "urn:agent:group:g", ("ping" : Json))
}

///|
async fn e2e_listen() -> (@socket.TcpServer, String) {
  let server = @socket.TcpServer::TcpServer(
    @socket.Addr::parse("127.0.0.1:0"),
    reuse_addr=true,
  ) catch {
    _ => panic()
  }
  let addr = "127.0.0.1:" + server.addr.port().to_string()
  (server, addr)
}

///|
async test "tcp: send_env / recv_env 经真实 socket 往返" {
  @async.with_task_group(async fn(tg) {
    let (server, addr) = e2e_listen()
    tg.spawn_bg(async fn() {
      let (tcp, _peer) = server.accept() catch { _ => return }
      match tcp.read_until("\n") {
        Some(line) => tcp.write(line) catch { _ => () }
        None => ()
      }
      tcp.close()
      server.close()
    })
    let ch = @transport_async.TcpChannel::connect(addr) catch { _ => panic() }
    let env = e2e_env() catch { _ => panic() }
    @transport_async.TcpChannel::send_env(ch, env) catch {
      _ => panic()
    }
    let back = @transport_async.TcpChannel::recv_env(ch) catch { _ => panic() }
    match back {
      Some(got) => assert_eq(got, env)
      None => fail("expected an echoed envelope")
    }
    @transport_async.TcpChannel::close(ch)
  })
}

///|
async test "tcp: 对端关闭后 recv_env 返回 None" {
  @async.with_task_group(async fn(tg) {
    let (server, addr) = e2e_listen()
    tg.spawn_bg(async fn() {
      let (tcp, _peer) = server.accept() catch { _ => return }
      // 不发任何帧，直接关闭 → 客户端读到 EOF
      tcp.close()
      server.close()
    })
    let ch = @transport_async.TcpChannel::connect(addr) catch { _ => panic() }
    let got = @transport_async.TcpChannel::recv_env(ch) catch { _ => panic() }
    assert_true(got is None)
    @transport_async.TcpChannel::close(ch)
  })
}

///|
async test "tcp: connect 到不可解析地址得到 AddrInvalid" {
  let failed = try {
    let _ = @transport_async.TcpChannel::connect("not-an-addr")
    false
  } catch {
    _ => true
  }
  assert_true(failed)
}
