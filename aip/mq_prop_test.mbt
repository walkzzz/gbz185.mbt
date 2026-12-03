// MQ 分发模型属性测试（quickcheck，seed 固定可复现；ARCH §3.5 投递语义的可执行投影）

///|
fn mk_env_p(
  sender : String,
  recipient : String,
  seq : Int64,
) -> @aip.AipEnvelope {
  {
    envelope_version: @aip.envelope_version(),
    sender_urn: sender,
    recipient_urn: recipient,
    seq,
    timestamp: 0L,
    kind: @aip.Event,
    payload: ("ok" : Json),
  }
}

///|
test "property: per-recipient pop order equals publish order (FIFO)" {
  @quickcheck.check(
    fn(n : Int32) -> Bool {
      let count = (n & 15) + 1
      let recips = ["urn:agent:a", "urn:agent:b", "urn:agent:c"]
      let b = @aip.MqBroker::new()
      let expected : Map[String, Array[Int64]] = Map([])
      let mut ok = true
      for i in 0..<count {
        let r = recips[i % 3]
        let seq = (i + 1).to_int64()
        let p_ok = try {
          @aip.MqBroker::publish(b, mk_env_p("urn:agent:s", r, seq))
          true
        } catch {
          _ => false
        }
        ok = ok && p_ok
        match expected.get(r) {
          Some(arr) => arr.push(seq)
          None => expected[r] = [seq]
        }
      }
      if !ok {
        return false
      }
      // 逐收件人排空队列：pop 序 == 发布子序列
      for r in recips {
        let got : Array[Int64] = []
        for env = b.pop_next(r); env is Some(_); {
          match env {
            Some(e) => got.push(e.seq)
            None => ()
          }
          continue b.pop_next(r)
        } nobreak {
          ()
        }
        let exp = expected.get(r).unwrap_or([])
        if got.length() != exp.length() {
          return false
        }
        for i in 0..<got.length() {
          if got[i] != exp[i] {
            return false
          }
        }
      }
      b.total_pending() == 0
    },
    count=200,
    seed=2035,
  )
}

///|
test "property: queue bounds hold and pop drains everything published" {
  @quickcheck.check(
    fn(n : Int32) -> Bool {
      let count = (n & 31) + 1
      let cap = ((n >> 5) & 3) + 1
      let b = @aip.MqBroker::new(max_queue_length=cap)
      let recips = ["urn:agent:a", "urn:agent:b"]
      for i in 0..<count {
        let r = recips[i % 2]
        let seq = (i + 1).to_int64()
        // 满则显式背压（Mq 拒绝），合法入队不受影响
        @aip.MqBroker::publish(b, mk_env_p("urn:agent:s", r, seq)) catch {
          _ => ()
        }
      }
      let mut total = 0
      for r in recips {
        total += b.pending_count(r)
        if b.pending_count(r) > cap {
          return false
        }
      }
      // 排空后投递总数守恒
      let mut popped = 0
      for r in recips {
        for env = b.pop_next(r); env is Some(_); {
          popped += 1
          continue b.pop_next(r)
        } nobreak {
          ()
        }
      }
      popped == total && b.total_pending() == 0
    },
    count=200,
    seed=2036,
  )
}
