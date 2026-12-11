// GB/Z 185-2026 AIP minimal demo: agent node -> session -> fanout -> section 9 assertion.
// Run: moon run examples/echo_demo
//
// Section 9 assertion signing uses real SM2 via signer package (mac = SM2(sk, canonical_claims, signing_id) -> hex).
// See examples/sm2_assertion for notes about demo key and nonce derivation.
//
// Process credential (cai_ref): this demo treats cai_ref as PEM (X.509 certificate material).
// CAIVerifier performs real verification via moonbitstack/mooncred x509.verify (demo anchor = self-signed root PEM, fixed now).
// Distinction: here we verify trustworthiness of process credential material (chain verification).
// iss/aud and trusted_issuers in assertions are a different layer (assertion issuer trust anchors).

///|
priv struct DemoPemCredentialVerifier {
  roots_pem : String
  now : Int64
}

///|
fn new_demo_cred_verifier() -> DemoPemCredentialVerifier {
  let cn = "urn:agent:walkzzz:demo"
  let root_pem = @sm2_assertion.demo_ca_pem(cn)
  { roots_pem: root_pem, now: 1765000000L, }
}

///|
impl @registry.CAIVerifier for DemoPemCredentialVerifier with fn verify(
  self,
  cai_ref,
  subject_urn,
) {
  if cai_ref.length() == 0 {
    return None
  }
  let ders = @x509.pems(cai_ref) catch { _ => return None }
  if ders.length() == 0 {
    return None
  }
  let roots = @x509.Roots::pem(self.roots_pem) catch { _ => return None }
  let _ = @x509.verify(ders[:], roots, now=self.now) catch { _ => return None }
  let cert = @x509.parse(ders[0][:]) catch { _ => return None }
  let subject = match cert.subject.cn() {
    Some(cn) => cn
    None => return None
  }
  if subject != subject_urn {
    return None
  }
  let issuer = match cert.issuer.cn() {
    Some(cn) => cn
    None => ""
  }
  Some(
    @registry.CredentialVerdict::new(
      subject_urn=subject,
      issuer_urn=issuer,
      fingerprint=@sm.sm3_hex(ders[0]),
    ),
  )
}

///|
pub fn run() -> Unit {
  let node = @discovery.AgentNode::from_frontmatter(
    "urn:agent:walkzzz:demo",
    "Demo Agent",
    Active,
    true,
    ["skill:demo"],
    ["text"],
    ["text"],
  )
  println("Agent: \{node.urn} (ACS caps=\{node.acs.capabilities.length()})")
  let session = @aip.AipSession::open(
    "demo-session", "urn:agent:walkzzz:demo", "urn:agent:peer",
  )
  let env = session.send(TaskRequest, ("demo payload" : Json)) catch {
    _ => abort("send failed")
  }
  println("Sent: seq=\{env.seq} -> \{env.recipient_urn}")
  let reply = {
    ..env,
    sender_urn: "urn:agent:peer",
    recipient_urn: "urn:agent:walkzzz:demo",
    seq: 1L,
  }
  let msg = session.recv(reply) catch { _ => abort("recv failed") }
  println("Recv: \{msg.message_id} payload=\{msg.payload.stringify()}")
  let out = @aip.fanout(env, ["urn:agent:m1", "urn:agent:m2"][:])
  println("Fanout: \{out.length()} envelopes")
  let registry = @registry.TokenRegistry::new()
  let cred_verifier = new_demo_cred_verifier()
  let _ = @registry.TokenRegistry::register(registry, node, cred_verifier) catch {
    e => abort("register failed: " + e.to_string())
  }
  let signer = @sm2_assertion.demo_signer()
  let cn = "urn:agent:walkzzz:demo"
  let root_pem = @sm2_assertion.demo_ca_pem(cn)
  let assertion = @registry.TokenRegistry::issue_assertion(
    registry,
    node.urn,
    root_pem,
    cred_verifier,
    signer,
    session_id=session.session_id(),
    now=1000L,
    ttl=300L,
    issuer=session.local_urn(),
    audience=session.remote_urn(),
    scope=["cap:echo"],
    challenge="chal:demo-1",
  ) catch {
    e =>
      abort(
        "issue_assertion failed (process cred PEM verify): " + e.to_string(),
      )
  }
  println(
    "Assertion: subject=\{assertion.subject_urn()} session=\{assertion.session_id()} exp=\{assertion.expires_at()}",
  )
  println(
    "Assertion MAC: SM2 id=\{signer.signing_id().length()}B len=\{assertion.mac().length()}",
  )
  println(
    "Assertion binding: v\{assertion.claims_version()} iss=\{assertion.issuer()} aud=\{assertion.audience()}",
  )
  println(
    "Assertion credential: SM3(cai_ref)=\{assertion.credential_fingerprint()}",
  )
  println(
    "Assertion scope: scope=\{@registry.scope_text(assertion.scope())} chal=\{assertion.challenge()}",
  )
  let audit = @registry.AuditChain::new()
  let _ = audit.append(
    @sm2_assertion.demo_digest(),
    "assert:\{assertion.subject_urn()}",
  )
  let _ = audit.append(
    @sm2_assertion.demo_digest(),
    "authorize:\{assertion.session_id()}",
  )
  println(
    "Audit chain: entries=\{audit.len()} head=\{audit.head()[:16]} verify=\{audit.verify(@sm2_assertion.demo_digest())}",
  )
  let authorized = @registry.TokenRegistry::authorize_session(
    registry,
    assertion,
    signer,
    session.session_id(),
    now=1001L,
    issuer=session.local_urn(),
    audience=session.remote_urn(),
    scope=["cap:echo"],
    challenge="chal:demo-1",
    credential=assertion.credential_fingerprint(),
  ) catch {
    _ => abort("authorize failed")
  }
  println("Authorized session: \{authorized}")
  let replay = @registry.TokenRegistry::authorize_session(
    registry,
    assertion,
    signer,
    session.session_id(),
    now=1002L,
    issuer=session.local_urn(),
    audience=session.remote_urn(),
    credential=assertion.credential_fingerprint(),
  ) catch {
    _ => abort("replay check failed")
  }
  println("Replay rejected: \{!replay}")
  let tampered = assertion.claims().replace(old="exp=1300", new="exp=9300")
  println(
    "Tampered claims rejected: \{!signer.verify_claims(tampered, assertion.mac())}",
  )
  let (chain_auth, chain_recv, chain_revoked) = @sm2_assertion.run_guarded_chain(
    "urn:agent:walkzzz:demo", "urn:agent:peer", "demo-session",
  )
  println(
    "Guarded chain: authorized=\{chain_auth} recv=\{chain_recv} revoked_rejects=\{chain_revoked}",
  )
  println("Session messages: \{session.message_count()}")
}
