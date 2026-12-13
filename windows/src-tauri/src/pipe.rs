// Relay server for notchmeow-hook.
//
// Windows: the named pipe `\\.\pipe\notchmeow-<sid>`, one instance per connection.
// Linux: the Unix socket `$XDG_RUNTIME_DIR/notchmeow.sock`. Every hook event is
// forwarded to the island as a `hook` event. `PermissionRequest` is the only one
// that keeps its connection open: it waits for the island's decision and writes
// it back on the same connection, which is how approving from the island works.
//
// Claude Code is never blocked by us. Three things guarantee it:
//   * notchmeow-hook gives the connection 300 ms and exits cleanly if we are closed;
//   * we only wait for a human once the island has taken the request (on screen,
//     or queued behind a card that is), so a paused island or a webview that is
//     not listening costs a few hundred milliseconds, not two minutes;
//   * whatever happens we drop the connection after the decision timeout, and
//     the terminal takes over.
//
// What we write back is the bare word `allow` or `deny`. Turning that into the
// documented hookSpecificOutput JSON is notchmeow-hook's job, so the wire format
// Claude Code expects lives in exactly one place.

use std::collections::HashMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Mutex;
use std::time::Duration;

use serde_json::{json, Value};
use tauri::{AppHandle, Emitter, Manager};
use tokio::io::{AsyncRead, AsyncReadExt, AsyncWrite, AsyncWriteExt};
#[cfg(windows)]
use tokio::net::windows::named_pipe::{NamedPipeServer, ServerOptions};
use tokio::sync::mpsc;

use crate::island::WINDOW_LABEL;
use crate::log;

/// Slightly under notchmeow-hook's own 110 s wait, so we always answer first.
const DECISION_TIMEOUT: Duration = Duration::from_secs(108);
/// How long the island gets to say it has taken the request (on screen or queued). This is the whole of B4:
/// without it, an island that is paused, hidden behind a crashed webview or
/// simply not listening would leave Claude Code staring at a prompt nobody can
/// see for nearly two minutes.
const ACK_TIMEOUT: Duration = Duration::from_millis(800);
const MAX_PAYLOAD: usize = 1 << 20;

/// What the island can say about a permission request.
pub enum Reply {
    /// The request is on the island (on screen, or queued behind another card) and a human can act on it.
    Ack,
    /// A human clicked: `allow` or `deny`.
    Decision(String),
    /// Nobody can act on it — paused, a stepped-back or tagged agent's request, the queue is full, or its session ended.
    Decline,
}

/// Permission requests the island has been told about.
#[derive(Default)]
pub struct Pending(pub Mutex<HashMap<String, mpsc::Sender<Reply>>>);

static COUNTER: AtomicU64 = AtomicU64::new(1);

/// `\\.\pipe\notchmeow-<sid>` — must match notchmeow-hook's `pipe_path()` exactly.
#[cfg(windows)]
pub fn pipe_name() -> String {
    let key = crate::platform::current_user_sid()
        .unwrap_or_else(|| std::env::var("USERNAME").unwrap_or_else(|_| "user".into()));
    format!(r"\\.\pipe\notchmeow-{key}")
}

#[cfg(windows)]
pub fn start(app: AppHandle) {
    tauri::async_runtime::spawn(async move {
        let name = pipe_name();
        // first_pipe_instance also means we refuse to join a pipe somebody else
        // already owns under our name, rather than serving on top of it.
        let mut server = match ServerOptions::new().first_pipe_instance(true).create(&name) {
            Ok(s) => s,
            Err(err) => {
                log::line(format!("cannot open the relay pipe: {err}"));
                return;
            }
        };
        loop {
            if server.connect().await.is_err() {
                // A failed instance never connects again (upstream #853): listen on a fresh one. The fresh instance
                // replaces the failed one when it can be created; if creating it fails, the old one stays and the
                // loop tries again after the pause below.
                if let Ok(fresh) = ServerOptions::new().create(&name) {
                    server = fresh;
                }
                tokio::time::sleep(Duration::from_millis(200)).await;
                continue;
            }
            // Hand the connected instance to a task and listen on a fresh one.
            let next = match ServerOptions::new().create(&name) {
                Ok(s) => s,
                Err(err) => {
                    log::line(format!("cannot reopen the relay pipe: {err}"));
                    return;
                }
            };
            let connected = std::mem::replace(&mut server, next);
            let app = app.clone();
            tauri::async_runtime::spawn(async move { handle(app, connected).await });
        }
    });
}

#[cfg(target_os = "linux")]
pub fn start(app: AppHandle) {
    use std::os::unix::fs::PermissionsExt;
    use tokio::net::UnixListener;

    tauri::async_runtime::spawn(async move {
        let Some(path) = crate::platform::relay_socket_path() else {
            log::line("no private runtime directory ($XDG_RUNTIME_DIR) — Claude Code hooks are inactive");
            return;
        };
        // A socket file left behind by a crash answers nothing and can go. One
        // that answers belongs to a NotchMeow that is still running: like
        // first_pipe_instance on Windows, we refuse to serve on top of it.
        if path.exists() {
            if std::os::unix::net::UnixStream::connect(&path).is_ok() {
                log::line("another NotchMeow already serves the relay socket");
                return;
            }
            let _ = std::fs::remove_file(&path);
        }
        let listener = match UnixListener::bind(&path) {
            Ok(l) => l,
            Err(err) => {
                log::line(format!("cannot open the relay socket: {err}"));
                return;
            }
        };
        // The runtime directory is already 0700; this is belt and braces.
        let _ = std::fs::set_permissions(&path, std::fs::Permissions::from_mode(0o600));
        let uid = unsafe { libc::getuid() };
        loop {
            let stream = match listener.accept().await {
                Ok((stream, _)) => stream,
                Err(_) => {
                    tokio::time::sleep(Duration::from_millis(200)).await;
                    continue;
                }
            };
            // Only the relay run by our own user may drive the island.
            if !matches!(stream.peer_cred(), Ok(c) if c.uid() == uid) {
                log::line("refused a relay connection from another user");
                continue;
            }
            let app = app.clone();
            tauri::async_runtime::spawn(async move { handle(app, stream).await });
        }
    });
}

/// One accepted relay connection, whatever carries it.
trait Relay: AsyncRead + AsyncWrite + Unpin {
    /// Ends the conversation once everything has been written.
    fn finish(&mut self) {}
}

#[cfg(windows)]
impl Relay for NamedPipeServer {
    fn finish(&mut self) {
        let _ = self.disconnect();
    }
}

/// Dropping the stream closes it; the relay reads up to our newline first.
#[cfg(target_os = "linux")]
impl Relay for tokio::net::UnixStream {}

async fn handle(app: AppHandle, mut pipe: impl Relay) {
    let mut buf = Vec::new();
    let mut chunk = [0u8; 4096];
    loop {
        match pipe.read(&mut chunk).await {
            Ok(0) => break,
            Ok(n) => {
                buf.extend_from_slice(&chunk[..n]);
                if buf.contains(&b'\n') || buf.len() > MAX_PAYLOAD {
                    break;
                }
            }
            Err(_) => return,
        }
    }
    let line = match buf.iter().position(|b| *b == b'\n') {
        Some(i) => &buf[..i],
        None => &buf[..],
    };
    let Ok(mut payload) = serde_json::from_slice::<Value>(line) else { return };
    if !payload.is_object() {
        return;
    }

    let event = payload
        .get("hook_event_name")
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_string();

    if event != "PermissionRequest" {
        log::line(format!("hook {event}"));
        let _ = app.emit_to(WINDOW_LABEL, "hook", payload);
        pipe.finish();
        return;
    }

    let id = format!("{}-{}", std::process::id(), COUNTER.fetch_add(1, Ordering::Relaxed));
    let (tx, mut rx) = mpsc::channel::<Reply>(4);
    {
        let pending = app.state::<Pending>();
        pending.0.lock().unwrap().insert(id.clone(), tx);
    }
    payload["request_id"] = json!(id);
    log::line(format!("hook PermissionRequest id={id}"));
    let _ = app.emit_to(WINDOW_LABEL, "hook", payload);

    // The relay may hang up while we wait: it exits when the agent took the answer in its own app, or at its own 110 s. Then nobody is waiting for us.
    let decision = decide_or_hang_up(&id, &mut pipe, &mut rx).await;
    app.state::<Pending>().0.lock().unwrap().remove(&id);

    // No decision: say nothing at all. notchmeow-hook then writes nothing to stdout
    // and Claude Code asks in the terminal, exactly as if NotchMeow were closed.
    // The island is told, so a card still up for this request goes instead of holding the view with nobody to answer (B8; upstream F5, #857).
    match decision {
        Some(d) => {
            let _ = pipe.write_all(format!("{d}\n").as_bytes()).await;
            let _ = pipe.flush().await;
        }
        None => {
            let _ = app.emit_to(WINDOW_LABEL, "approval-expired", &id);
        }
    }
    pipe.finish();
}

/// A click's decision, or None: the ack missed, a timeout, a decline, or the relay hung up (then nobody is waiting for us; nothing is written).
async fn decide_or_hang_up<R: AsyncRead + Unpin>(id: &str, pipe: &mut R, rx: &mut mpsc::Receiver<Reply>) -> Option<String> {
    tokio::select! {
        d = wait_for_decision(id, rx) => d,
        () = relay_gone(pipe) => {
            log::line(format!("hook id={id} relay hung up — card taken down"));
            None
        }
    }
}

/// Resolves when the relay closes its end of the connection, or the read fails. The relay sends one line and then only waits, so any stray byte is ignored.
async fn relay_gone<R: AsyncRead + Unpin>(relay: &mut R) {
    let mut byte = [0u8; 1];
    loop {
        match relay.read(&mut byte).await {
            Ok(0) | Err(_) => return,
            Ok(_) => continue,
        }
    }
}

/// Two waits: a short one for the island to take the request (on screen or queued), then the long one for a human.
async fn wait_for_decision(id: &str, rx: &mut mpsc::Receiver<Reply>) -> Option<String> {
    match tokio::time::timeout(ACK_TIMEOUT, rx.recv()).await {
        Ok(Some(Reply::Ack)) => {}
        // A click that beats the ack is still a click.
        Ok(Some(Reply::Decision(d))) => {
            log::line(format!("hook id={id} answered {d}"));
            return Some(d);
        }
        Ok(Some(Reply::Decline)) => {
            log::line(format!("hook id={id} not shown — terminal takes over"));
            return None;
        }
        Ok(None) => return None,
        Err(_) => {
            log::line(format!("hook id={id} island never acknowledged — terminal takes over"));
            return None;
        }
    }

    match tokio::time::timeout(DECISION_TIMEOUT, rx.recv()).await {
        Ok(Some(Reply::Decision(d))) => {
            log::line(format!("hook id={id} answered {d}"));
            Some(d)
        }
        Ok(Some(Reply::Decline)) => {
            log::line(format!("hook id={id} released without a decision"));
            None
        }
        _ => {
            log::line(format!("hook id={id} timed out — terminal takes over"));
            None
        }
    }
}

fn send(app: &AppHandle, request_id: &str, reply: Reply, keep: bool) {
    let sender = {
        let pending = app.state::<Pending>();
        let mut map = pending.0.lock().unwrap();
        if keep { map.get(request_id).cloned() } else { map.remove(request_id) }
    };
    match sender {
        Some(tx) => {
            let _ = tx.try_send(reply);
        }
        None => log::line(format!("reply for id={request_id} — no pending request")),
    }
}

/// The island has taken the request: it is on screen, or queued behind a card. The long wait may begin.
pub fn acknowledge(app: &AppHandle, request_id: &str) {
    send(app, request_id, Reply::Ack, true);
}

/// Nobody can act on this one — paused, the queue is full, or the island has no card for it.
pub fn decline(app: &AppHandle, request_id: &str) {
    log::line(format!("decline id={request_id}"));
    send(app, request_id, Reply::Decline, false);
}

/// Called by the island's Allow / Deny buttons. Only ever a bare word: turning
/// it into Claude Code's JSON is notchmeow-hook's job.
pub fn answer(app: &AppHandle, request_id: &str, decision: &str) {
    let word = match decision {
        "allow" | "always" => "allow",
        _ => "deny",
    };
    log::line(format!("decision id={request_id} {word}"));
    send(app, request_id, Reply::Decision(word.to_string()), false);
}

#[cfg(test)]
mod tests {
    use super::*;
    use tokio::io::AsyncWriteExt;

    #[tokio::test]
    async fn the_relay_hanging_up_is_seen() {
        let (mut ours, theirs) = tokio::io::duplex(64);
        drop(theirs);
        tokio::time::timeout(Duration::from_secs(1), relay_gone(&mut ours)).await.expect("a closed relay is seen at once");
    }

    #[tokio::test]
    async fn a_relay_that_waits_quietly_is_not_gone() {
        let (mut ours, _theirs) = tokio::io::duplex(64);
        assert!(tokio::time::timeout(Duration::from_millis(100), relay_gone(&mut ours)).await.is_err(), "a quiet relay is still waiting");
    }

    #[tokio::test]
    async fn stray_bytes_do_not_end_the_wait_but_a_hang_up_after_them_does() {
        let (mut ours, mut theirs) = tokio::io::duplex(64);
        theirs.write_all(b"x").await.unwrap();
        assert!(tokio::time::timeout(Duration::from_millis(100), relay_gone(&mut ours)).await.is_err());
        drop(theirs);
        tokio::time::timeout(Duration::from_secs(1), relay_gone(&mut ours)).await.expect("then the hang-up is seen");
    }

    #[tokio::test]
    async fn a_decision_still_wins_and_a_decline_is_no_decision() {
        let (tx, mut rx) = mpsc::channel::<Reply>(4);
        tx.send(Reply::Ack).await.unwrap();
        tx.send(Reply::Decision("allow".into())).await.unwrap();
        assert_eq!(wait_for_decision("t1", &mut rx).await.as_deref(), Some("allow"));
        let (tx, mut rx) = mpsc::channel::<Reply>(4);
        tx.send(Reply::Decline).await.unwrap();
        assert_eq!(wait_for_decision("t2", &mut rx).await, None);
    }

    #[tokio::test]
    async fn a_click_while_the_relay_is_quiet_wins_and_the_pipe_still_carries_it() {
        let (mut ours, mut theirs) = tokio::io::duplex(64);
        let (tx, mut rx) = mpsc::channel::<Reply>(4);
        tx.send(Reply::Ack).await.unwrap();
        tx.send(Reply::Decision("allow".into())).await.unwrap();
        let d = decide_or_hang_up("t3", &mut ours, &mut rx).await;
        assert_eq!(d.as_deref(), Some("allow"));
        // What `handle` does next: the dropped read must not have cost us the write.
        ours.write_all(format!("{}\n", d.unwrap()).as_bytes()).await.unwrap();
        let mut got = [0u8; 6];
        tokio::time::timeout(Duration::from_secs(1), theirs.read_exact(&mut got)).await.expect("the relay hears it").unwrap();
        assert_eq!(&got, b"allow\n");
    }

    #[tokio::test]
    async fn a_hang_up_in_the_long_wait_is_no_decision_and_writes_nothing() {
        let (mut ours, mut theirs) = tokio::io::duplex(64);
        let (tx, mut rx) = mpsc::channel::<Reply>(4);
        tx.send(Reply::Ack).await.unwrap();
        theirs.shutdown().await.unwrap(); // the relay's end goes quiet for good: our read sees the end
        let d = tokio::time::timeout(Duration::from_secs(1), decide_or_hang_up("t4", &mut ours, &mut rx)).await.expect("the hang-up ends the wait at once");
        assert_eq!(d, None);
        let mut b = [0u8; 1];
        assert!(tokio::time::timeout(Duration::from_millis(50), theirs.read(&mut b)).await.is_err(), "nothing was written to the relay");
    }

    #[tokio::test(start_paused = true)]
    async fn a_hang_up_during_the_ack_wait_ends_it_before_the_ack_would_have_expired() {
        let (mut ours, theirs) = tokio::io::duplex(64);
        let (_tx, mut rx) = mpsc::channel::<Reply>(4);
        drop(theirs);
        let t0 = tokio::time::Instant::now();
        assert_eq!(decide_or_hang_up("t5", &mut ours, &mut rx).await, None);
        assert!(t0.elapsed() < ACK_TIMEOUT, "ended by the hang-up, not by the missed ack");
    }

    /// The real Unix socket, as the Linux relay uses it: a relay that sent its line and keeps its socket open is still waiting, the server's answer reaches it, and a close is seen.
    #[cfg(target_os = "linux")]
    #[tokio::test]
    async fn a_unix_relay_with_its_socket_open_is_waiting_and_its_hang_up_is_seen() {
        let (mut ours, mut theirs) = tokio::net::UnixStream::pair().unwrap();
        theirs.write_all(b"{\"x\":1}\n").await.unwrap();
        assert!(tokio::time::timeout(Duration::from_millis(300), relay_gone(&mut ours)).await.is_err(), "an open relay is still waiting");
        ours.write_all(b"allow\n").await.unwrap();
        let mut got = [0u8; 6];
        tokio::time::timeout(Duration::from_secs(1), theirs.read_exact(&mut got)).await.expect("the relay hears the answer").unwrap();
        assert_eq!(&got, b"allow\n");
        drop(theirs);
        tokio::time::timeout(Duration::from_secs(1), relay_gone(&mut ours)).await.expect("then the hang-up is seen");
    }
}
