import { useEffect, useState } from "react";
import { useI18n } from "../i18n";
import { api, ChatMessage } from "../services/api";

/** Secure messaging with patients. Refreshes every 5 seconds. */
export default function MessagesPage() {
  const { t } = useI18n();
  const [peers, setPeers] = useState<{ id: string; fullName: string }[]>([]);
  const [peer, setPeer] = useState<string | null>(null);
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [text, setText] = useState("");

  useEffect(() => { api.peers().then(setPeers).catch(() => setPeers([])); }, []);
  useEffect(() => {
    if (!peer) return;
    const load = () => api.conversation(peer).then(setMessages).catch(() => setMessages([]));
    load();
    const timer = setInterval(load, 5000);
    return () => clearInterval(timer);
  }, [peer]);

  async function send() {
    if (!peer || !text.trim()) return;
    await api.sendMessage(peer, text);
    setText("");
    setMessages(await api.conversation(peer));
  }

  return (
    <>
      <h1>{t("messages")}</h1>
      <div style={{ display: "flex", gap: 8, marginBottom: 12, flexWrap: "wrap" }}>
        {peers.map((p) => <button key={p.id} className="btn" onClick={() => setPeer(p.id)}>{p.fullName}</button>)}
        {peers.length === 0 && <span>{t("noData")}</span>}
      </div>
      {peer && (
        <div className="card" style={{ display: "grid", gap: 8 }}>
          {messages.map((m) => <div key={m.id} style={{ textAlign: m.recipientId === peer ? "right" : "left" }}>{m.body}</div>)}
          <div style={{ display: "flex", gap: 8 }}>
            <input style={{ flex: 1 }} value={text} onChange={(e) => setText(e.target.value)} onKeyDown={(e) => e.key === "Enter" && send()} />
            <button className="btn" onClick={send}>{t("send")}</button>
          </div>
        </div>
      )}
    </>
  );
}
