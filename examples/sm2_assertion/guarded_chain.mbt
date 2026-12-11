// GB/Z 185.3 section 9 and GB/Z 185.6 session handoff runnable chain.
// Process credential verification (real PEM + mooncred x509) -> assertion issuance (SM2) -> session authorization -> AIP recv gate.

///|
/// Runs full chain: returns (authorized_ok, received_after_auth, rejected_after_revoke).
pub fn run_guarded_chain(
  urn : String,
  peer_urn : String,
  session_id : String,
) -> (Bool, Bool, Bool) {
  let reg = demo_registry(urn)
  let signer = demo_signer()
  try {
    let cred = DemoCredential::for_subject(urn)
    let pem = demo_ca_pem(urn)
    let a = @registry.TokenRegistry::issue_assertion(
      reg,
      urn,
      pem,
      cred,
      signer,
      session_id~,
      now=1000L,
      ttl=300L,
    )
    let authorized = @registry.TokenRegistry::authorize_session(
      reg,
      a,
      signer,
      session_id,
      now=1001L,
      credential=a.credential_fingerprint(),
    )
    if !authorized {
      return (false, false, false)
    }
    let auth = @aip.AuthorizedSessions::new()
    auth.grant(session_id, expires_at=a.expires_at())
    let peer = @aip.AipSession::open(session_id, peer_urn, urn)
    let receiver = @aip.AipSession::open(session_id, urn, peer_urn)
    let env = peer.send(Event, Json::empty_object(), timestamp=1001L) catch {
      _ => panic()
    }
    let _ = receiver.recv_authorized(env, auth, now=1001L) catch {
      _ => panic()
    }
    let received = true
    auth.revoke(session_id)
    let mut rejected_after_revoke = false
    try {
      let env2 = peer.send(Event, Json::empty_object(), timestamp=1002L) catch {
        _ => panic()
      }
      let _ = receiver.recv_authorized(env2, auth, now=1002L)
      panic()
    } catch {
      Authorization(_) => rejected_after_revoke = true
      _ => panic()
    }
    (true, received, rejected_after_revoke)
  } catch {
    _ => (false, false, false)
  }
}
