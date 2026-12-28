import { FormEvent, useEffect, useMemo, useRef, useState } from "react";
import { FiArrowUp, FiImage, FiMessageCircle, FiPaperclip } from "react-icons/fi";
import { useI18n } from "../i18n";
import { api, ChatMessage, ChatPeer } from "../services/api";
import "./messages.css";

const MAX_MEDIA_BYTES = 10 * 1024 * 1024;
const ACCEPTED_MEDIA = "image/jpeg,image/png,image/webp,image/gif,video/mp4,video/webm,video/quicktime";

export default function MessagesPage() {
  const { t, lang } = useI18n();
  const [peers, setPeers] = useState<ChatPeer[]>([]);
  const [peerId, setPeerId] = useState<string | null>(null);
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [text, setText] = useState("");
  const [file, setFile] = useState<File | null>(null);
  const [media, setMedia] = useState<Record<string, string>>({});
  const [loading, setLoading] = useState(true);
  const [sending, setSending] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const fileInput = useRef<HTMLInputElement>(null);
  const listEnd = useRef<HTMLDivElement>(null);
  const selectedPeer = useMemo(() => peers.find((item) => item.id === peerId) ?? null, [peers, peerId]);

  useEffect(() => {
    let active = true;
    api.peers().then((items) => {
      if (!active) return;
      setPeers(items);
      setPeerId(items[0]?.id ?? null);
      setError(null);
    }).catch((requestError: unknown) => {
      if (active) setError(errorMessage(requestError, t("messagesLoadFailed")));
    }).finally(() => { if (active) setLoading(false); });
    return () => { active = false; };
  }, [t]);

  useEffect(() => {
    if (!peerId) {
      setMessages([]);
      return;
    }
    let active = true;
    const load = async () => {
      try {
        const result = await api.conversation(peerId);
        if (active) {
          setMessages(result);
          setError(null);
        }
      } catch (requestError: unknown) {
        if (active) setError(errorMessage(requestError, t("messagesLoadFailed")));
      }
    };
    void load();
    const receive = (event: Event) => {
      const message = (event as CustomEvent<ChatMessage>).detail;
      if (message?.senderId === peerId || message?.recipientId === peerId) void load();
    };
    window.addEventListener("salomat:message", receive);
    return () => {
      active = false;
      window.removeEventListener("salomat:message", receive);
    };
  }, [peerId, t]);

  useEffect(() => {
    let active = true;
    const urls: string[] = [];
    for (const message of messages) {
      if (!message.mediaUrl) continue;
      void api.messageMedia(message.id).then((blob) => {
        if (!active) return;
        const url = URL.createObjectURL(blob);
        urls.push(url);
        setMedia((current) => ({ ...current, [message.id]: url }));
      }).catch((requestError: unknown) => {
        if (active) setError(errorMessage(requestError, t("attachmentLoadFailed")));
      });
    }
    return () => {
      active = false;
      urls.forEach((url) => URL.revokeObjectURL(url));
      setMedia({});
    };
  }, [messages, t]);

  useEffect(() => { listEnd.current?.scrollIntoView({ behavior: "smooth", block: "end" }); }, [messages]);

  async function send(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!peerId || sending || (!text.trim() && !file)) return;
    if (file && file.size > MAX_MEDIA_BYTES) {
      setError(t("attachmentTooLarge"));
      return;
    }
    setSending(true);
    setError(null);
    try {
      if (file) await api.sendMessageMedia(peerId, text, file);
      else await api.sendMessage(peerId, text.trim());
      setText("");
      setFile(null);
      if (fileInput.current) fileInput.current.value = "";
      setMessages(await api.conversation(peerId));
    } catch (requestError: unknown) {
      setError(errorMessage(requestError, t("messageSendFailed")));
    } finally {
      setSending(false);
    }
  }

  return (
    <section className="admin-chat-page">
      <header className="admin-chat-title">
        <div className="admin-chat-title-mark"><FiMessageCircle aria-hidden="true" /></div>
        <div><h1>{t("messages")}</h1><p>{t("messagesIntro")}</p></div>
      </header>
      {error && <p className="admin-chat-error" role="alert">{error}</p>}
      <div className="admin-chat-workspace">
        <aside className="admin-chat-contacts" aria-label={t("chatContacts")}>
          <div className="admin-chat-contact-heading"><strong>{t("patients")}</strong><span>{peers.length}</span></div>
          {loading ? <p className="admin-chat-empty">{t("loading")}</p> : peers.length === 0 ? (
            <p className="admin-chat-empty">{t("noChatContacts")}</p>
          ) : peers.map((peer) => (
            <button type="button" className={`admin-chat-contact${peer.id === peerId ? " is-active" : ""}`}
              key={peer.id} onClick={() => setPeerId(peer.id)}>
              <span className="admin-chat-avatar">{peer.fullName.trim().slice(0, 1).toLocaleUpperCase()}</span>
              <span className="admin-chat-contact-copy"><strong>{peer.fullName}</strong><small>{t("secureCareChat")}</small></span>
            </button>
          ))}
        </aside>
        <div className="admin-chat-conversation">
          {selectedPeer ? (
            <>
              <header className="admin-chat-conversation-head">
                <span className="admin-chat-avatar">{selectedPeer.fullName.trim().slice(0, 1).toLocaleUpperCase()}</span>
                <div><strong>{selectedPeer.fullName}</strong><span>{t("secureCareChat")}</span></div>
              </header>
              <div className="admin-chat-transcript" aria-live="polite">
                {messages.length === 0 ? (
                  <div className="admin-chat-empty-state"><FiMessageCircle aria-hidden="true" /><p>{t("startConversation")}</p></div>
                ) : messages.map((message) => {
                  const mine = message.recipientId === peerId;
                  return (
                    <article className={`admin-chat-bubble${mine ? " is-mine" : ""}`} key={message.id}>
                      {message.mediaType?.startsWith("image/") && media[message.id] && (
                        <img src={media[message.id]} alt={message.mediaName ?? t("photo")} />
                      )}
                      {message.mediaType?.startsWith("video/") && media[message.id] && (
                        <video src={media[message.id]} controls preload="metadata">{t("videoUnavailable")}</video>
                      )}
                      {message.body && <p>{message.body}</p>}
                      {message.mediaName && <span className="admin-chat-filename">{message.mediaName}</span>}
                      <time dateTime={message.sentAt}>{new Date(message.sentAt).toLocaleTimeString(lang, { hour: "2-digit", minute: "2-digit" })}</time>
                    </article>
                  );
                })}
                <div ref={listEnd} />
              </div>
              <form className="admin-chat-composer" onSubmit={(event) => void send(event)}>
                {file && <div className="admin-chat-file"><FiPaperclip aria-hidden="true" /><span>{file.name}</span>
                  <button type="button" onClick={() => { setFile(null); if (fileInput.current) fileInput.current.value = ""; }} aria-label={t("removeAttachment")}>×</button>
                </div>}
                <div className="admin-chat-composer-row">
                  <input ref={fileInput} className="visually-hidden" type="file" accept={ACCEPTED_MEDIA}
                    onChange={(event) => setFile(event.target.files?.[0] ?? null)} />
                  <button className="admin-chat-attach" type="button" onClick={() => fileInput.current?.click()}
                    disabled={sending} title={t("attachPhotoVideo")} aria-label={t("attachPhotoVideo")}><FiImage aria-hidden="true" /></button>
                  <textarea rows={1} maxLength={2000} value={text} onChange={(event) => setText(event.target.value)}
                    placeholder={t("writeMessage")} aria-label={t("writeMessage")}
                    onKeyDown={(event) => {
                      if (event.key === "Enter" && !event.shiftKey) {
                        event.preventDefault();
                        event.currentTarget.form?.requestSubmit();
                      }
                    }} />
                  <button className="admin-chat-send" type="submit" disabled={sending || (!text.trim() && !file)}
                    title={t("sendMessage")} aria-label={t("sendMessage")}><FiArrowUp aria-hidden="true" /></button>
                </div>
              </form>
            </>
          ) : (
            <div className="admin-chat-empty-state"><FiMessageCircle aria-hidden="true" /><h2>{t("selectChatContact")}</h2><p>{t("noChatContacts")}</p></div>
          )}
        </div>
      </div>
    </section>
  );
}

function errorMessage(error: unknown, fallback: string): string {
  return typeof error === "object" && error !== null && "message" in error
    && typeof error.message === "string" ? error.message : fallback;
}
