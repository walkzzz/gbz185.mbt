// GB/Z 185.6 AIP MQ 分发模型（互联面）：按收件人 FIFO 队列 + 容量背压 + 死信。
// sans-I/O：broker 只建模队列拓扑/顺序/容量/死信的协议语义；真实 MQ 后端
// （RabbitMQ/RocketMQ 等）由上层接入同一 publish/pop 契约面。
// 术语钉扎（ARCH §2.5/§3.5）：broker 不裁决 seq——防重放裁决保持在
// AipProtocol::receive（Z3 证明的 verify.inbox_advance）；组内编排属上层。
// AIP MQ dispatch model (GB/Z 185.6 interconnect surface): per-recipient FIFO queues
// with capacity backpressure and dead-letter recording. sans-I/O: the broker models
// queue topology/ordering/capacity/dead-letter protocol semantics only; real MQ
// backends join the same publish/pop contract in the upper layer. The broker never
// judges seq — anti-replay stays in AipProtocol::receive (Z3-proved inbox_advance).

///|
/// 每收件人 FIFO 队列（head 索引摊销 O(1) pop；窗口耗尽时重置底阵回收内存）
#derive(Debug)
pub struct MqQueue {
  recipient_urn : String
  mut items : Array[AipEnvelope]
  mut head : Int32
}

///|
pub extend MqQueue with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 待投递消息数
pub fn MqQueue::pending(self : MqQueue) -> Int32 {
  self.items.length() - self.head
}

///|
/// 队首窥视（不消费）
pub fn MqQueue::front(self : MqQueue) -> AipEnvelope? {
  if self.head >= self.items.length() {
    None
  } else {
    Some(self.items[self.head])
  }
}

///|
/// FIFO 头部弹出；窗口耗尽时重置底阵
pub fn MqQueue::pop(self : MqQueue) -> AipEnvelope? {
  if self.head >= self.items.length() {
    return None
  }
  let env = self.items[self.head]
  self.head += 1
  if self.head == self.items.length() {
    self.items = []
    self.head = 0
  }
  Some(env)
}

///|
/// 尾部入队
pub fn MqQueue::push(self : MqQueue, env : AipEnvelope) -> Unit {
  self.items.push(env)
}

///|
/// 头部重新入队（瞬态失败重投路径；保持按发送者 seq 序）
pub fn MqQueue::requeue_front(self : MqQueue, env : AipEnvelope) -> Unit {
  self.items.insert(self.head, env)
}

///|
/// 死信条目（调用方判定不可投递后记录；内存数组，持久化属上层——与审计事件同口径 GAP-8）
#derive(Eq, Debug)
pub struct DeadLetterEntry {
  recipient_urn : String
  envelope : AipEnvelope
  reason : String
}

///|
pub extend DeadLetterEntry with Eq::{equal, not_equal}

///|
pub extend DeadLetterEntry with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// MQ 分发 broker：按收件人队列映射 + 每队列容量 + 死信
#derive(Debug)
pub struct MqBroker {
  queues : Map[String, MqQueue]
  max_queue_length : Int32
  max_queues : Int32
  dead_letters : Array[DeadLetterEntry]
}

///|
pub extend MqBroker with @moonbitlang/core/debug.Debug::{to_repr}

///|
/// 创建 broker（每收件人队列容量 max_queue_length / 队列表上限 max_queues，默认各 1024，与注册表容量同量级）
pub fn MqBroker::new(
  max_queue_length~ : Int32 = 1024,
  max_queues~ : Int32 = 1024,
) -> MqBroker {
  { queues: Map([]), max_queue_length, max_queues, dead_letters: [], }
}

///|
/// 收件人队列表容量上限（无界队列映射会因任意 recipient_urn 耗尽内存）
pub fn MqBroker::max_queues(self : MqBroker) -> Int32 {
  self.max_queues
}

///|
/// 新建队列前的容量检查（publish / requeue / fanout 共用 fail-closed 判据）
fn MqBroker::ensure_queue_slot(self : MqBroker) -> Unit raise AipError {
  guard self.max_queues > 0 && self.queues.length() < self.max_queues else {
    raise Mq(
      "queue table full: \{self.queues.length()} queues (max \{self.max_queues})",
    )
  }
}

///|
/// 每收件人队列容量
pub fn MqBroker::max_queue_length(self : MqBroker) -> Int32 {
  self.max_queue_length
}

///|
/// 已有队列的收件人清单（shortlex 确定性顺序：MoonBit String Compare 先长度后逐字符；
/// 与 peer_urns / urn_list 同口径，见 GAP-5）
pub fn MqBroker::queue_urns(self : MqBroker) -> Array[String] {
  let out : Array[String] = []
  for urn, _q in self.queues {
    out.push(urn)
  }
  out.sort()
  out
}

///|
/// 某收件人待投递数（无队列为 0）
pub fn MqBroker::pending_count(
  self : MqBroker,
  recipient_urn : String,
) -> Int32 {
  match self.queues.get(recipient_urn) {
    Some(q) => q.pending()
    None => 0
  }
}

///|
/// 全部待投递数
pub fn MqBroker::total_pending(self : MqBroker) -> Int32 {
  let mut total = 0
  for _urn, q in self.queues {
    total += q.pending()
  }
  total
}

///|
/// 入队（按 recipient_urn 寻址；满则显式背压拒绝、不静默丢弃；
/// 容量裁决使用形式化证明函数 verify.mq_publish_within_capacity）
pub fn MqBroker::publish(
  self : MqBroker,
  env : AipEnvelope,
) -> Unit raise AipError {
  guard env.recipient_urn != "" else { raise Mq("empty recipient urn") }
  match self.queues.get(env.recipient_urn) {
    Some(q) => {
      if !@verify.mq_publish_within_capacity(q.pending(), self.max_queue_length) {
        raise Mq(
          "queue full for \{env.recipient_urn}: \{q.pending()} >= \{self.max_queue_length}",
        )
      }
      q.push(env)
    }
    None => {
      if self.max_queue_length <= 0 {
        raise Mq(
          "queue full for \{env.recipient_urn}: \{0} >= \{self.max_queue_length}",
        )
      }
      self.ensure_queue_slot()
      self.queues[env.recipient_urn] = {
        recipient_urn: env.recipient_urn,
        items: [env],
        head: 0,
      }
    }
  }
}

///|
/// 队首窥视（不消费；无队列为 None）
pub fn MqBroker::front(self : MqBroker, recipient_urn : String) -> AipEnvelope? {
  match self.queues.get(recipient_urn) {
    Some(q) => q.front()
    None => None
  }
}

///|
/// FIFO 投递点：信封移交调用方（pop 后调用方持有，sans-I/O 无隐式 ack）
pub fn MqBroker::pop_next(
  self : MqBroker,
  recipient_urn : String,
) -> AipEnvelope? {
  match self.queues.get(recipient_urn) {
    Some(q) => q.pop()
    None => None
  }
}

///|
/// 头部重新入队（瞬态失败重投；重试预算由调用方管；容量校验同 publish）
pub fn MqBroker::requeue(
  self : MqBroker,
  recipient_urn : String,
  env : AipEnvelope,
) -> Unit raise AipError {
  guard recipient_urn != "" else { raise Mq("empty recipient urn") }
  guard env.recipient_urn == recipient_urn else {
    raise Mq(
      "requeue recipient mismatch: expected \{recipient_urn}, got \{env.recipient_urn}",
    )
  }
  match self.queues.get(recipient_urn) {
    Some(q) => {
      if !@verify.mq_publish_within_capacity(q.pending(), self.max_queue_length) {
        raise Mq(
          "queue full for \{recipient_urn}: \{q.pending()} >= \{self.max_queue_length}",
        )
      }
      q.requeue_front(env)
    }
    None => {
      if self.max_queue_length <= 0 {
        raise Mq(
          "queue full for \{recipient_urn}: \{0} >= \{self.max_queue_length}",
        )
      }
      self.ensure_queue_slot()
      self.queues[recipient_urn] = { recipient_urn, items: [env], head: 0, }
    }
  }
}

///|
/// 死信：记录不可投递消息（调用方已持有信封；broker 从不自动重投——毒消息不循环）
pub fn MqBroker::dead_letter(
  self : MqBroker,
  recipient_urn : String,
  env : AipEnvelope,
  reason : String,
) -> Unit {
  self.dead_letters.push({ recipient_urn, envelope: env, reason, })
}

///|
/// 死信条数
pub fn MqBroker::dead_letter_count(self : MqBroker) -> Int32 {
  self.dead_letters.length()
}

///|
/// 死信快照（拷贝）
pub fn MqBroker::dead_letters(self : MqBroker) -> Array[DeadLetterEntry] {
  self.dead_letters[:].to_owned()
}

///|
/// 群组扇出入队（GB/Z 185.6 §8.3）：成员按 URN 去重 → fanout（排除发送者）→
/// 容量原子预检（任一成员队列满则整批拒绝、零入队）→ 逐成员入队；返回投递成员数
pub fn MqBroker::publish_fanout(
  self : MqBroker,
  base : AipEnvelope,
  members : ArrayView[String],
) -> Int32 raise AipError {
  let unique : Array[String] = []
  for m in members {
    if !unique.contains(m) {
      unique.push(m)
    }
  }
  let envelopes = fanout(base, unique)
  let mut new_queues = 0
  for env in envelopes {
    match self.queues.get(env.recipient_urn) {
      None => new_queues += 1
      Some(_) => ()
    }
  }
  if new_queues > 0 && self.queues.length() + new_queues > self.max_queues {
    raise Mq(
      "fanout rejected: queue table full (\{self.queues.length()} + \{new_queues} > \{self.max_queues})",
    )
  }
  for env in envelopes {
    if !@verify.mq_publish_within_capacity(
        self.pending_count(env.recipient_urn),
        self.max_queue_length,
      ) {
      raise Mq("fanout rejected: queue full for \{env.recipient_urn}")
    }
  }
  for env in envelopes {
    self.publish(env)
  }
  envelopes.length()
}
