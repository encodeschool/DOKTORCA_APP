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

  async function loadPeers() {
    try {
      const result = await api.peers();
      setPeers(result);
      setPeerId((current) => current && result.some((item) => item.id === current)
        ? current : result[0]?.id ?? null);
      setError(null);
    } catch (requestError) {
      setError(errorMessage(requestError, t("messagesLoadFailed")));
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => { void loadPeers(); }, []);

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
      } catch (requestError) {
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
    const loaded: string[] = [];
    for (const message of messages) {
      if (!message.mediaUrl) continue;
      void api.messageMedia(message.id).then((blob) => {
        if (!active) return;
        const url = URL.createObjectURL(blob);
        loaded.push(url);
        setMedia((current) => ({ ...current, [message.id]: url }));
      }).catch((requestError) => {
        if (active) setError(errorMessage(requestError, t("attachmentLoadFailed")));
      });
    }
    return () => {
      active = false;
      loaded.forEach((url) => URL.revokeObjectURL(url));
      setMedia({});
    };
  }, [messages, t]);

  useEffect(() => {
    listEnd.current?.scrollIntoView({ behavior: "smooth", block: "end" });
  }, [messages]);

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
    } catch (requestError) {
      setError(errorMessage(requestError, t("messageSendFailed")));
    } finally {
      setSending(false);
    }
  }

  return (
    <section className="chat-page">
      <header className="chat-heading">
        <div className="chat-heading-mark"><FiMessageCircle aria-hidden="true" /></div>
        <div><h1>{t("messages")}</h1><p>{t("messagesIntro")}</p></div>
      </header>
      {error && <p className="chat-error" role="alert">{error}</p>}
      <div className="chat-workspace">
        <aside className="chat-contacts" aria-label={t("chatContacts")}>
          <div className="chat-contacts-heading"><strong>{t("careTeam")}</strong><span>{peers.length}</span></div>
          {loading ? <p className="chat-empty">{t("loading")}</p> : peers.length === 0 ? (
            <p className="chat-empty">{t("noChatContacts")}</p>
          ) : peers.map((peer) => (
            <button type="button" className={`chat-contact${peer.id === peerId ? " is-active" : ""}`}
              key={peer.id} onClick={() => setPeerId(peer.id)}>
              <span className="chat-contact-avatar">{peer.fullName.trim().slice(0, 1).toLocaleUpperCase()}</span>
              <span className="chat-contact-copy"><strong>{peer.fullName}</strong><small>{t("secureCareChat")}</small></span>
            </button>
          ))}
        </aside>
        <div className="chat-conversation">
          {selectedPeer ? (
            <>
              <header className="chat-conversation-heading">
                <span className="chat-contact-avatar">{selectedPeer.fullName.trim().slice(0, 1).toLocaleUpperCase()}</span>
                <div><strong>{selectedPeer.fullName}</strong><span>{t("secureCareChat")}</span></div>
              </header>
              <div className="chat-transcript" aria-live="polite">
                {messages.length === 0 ? (
                  <div className="chat-first-message"><FiMessageCircle aria-hidden="true" /><p>{t("startConversation")}</p></div>
                ) : messages.map((message) => {
                  const mine = message.recipientId === peerId;
                  return (
                    <article className={`chat-bubble${mine ? " is-mine" : ""}`} key={message.id}>
                      {message.mediaType?.startsWith("image/") && media[message.id] && (
                        <img className="chat-attachment-image" src={media[message.id]} alt={message.mediaName ?? t("photo")} />
                      )}
                      {message.mediaType?.startsWith("video/") && media[message.id] && (
                        <video className="chat-attachment-video" src={media[message.id]} controls preload="metadata">
                          {t("videoUnavailable")}
                        </video>
                      )}
                      {message.body && <p>{message.body}</p>}
                      {message.mediaName && <span className="chat-attachment-name">{message.mediaName}</span>}
                      <time dateTime={message.sentAt}>
                        {new Date(message.sentAt).toLocaleTimeString(lang, { hour: "2-digit", minute: "2-digit" })}
                      </time>
                    </article>
                  );
                })}
                <div ref={listEnd} />
              </div>
              <form className="chat-composer" onSubmit={(event) => void send(event)}>
                {file && <div className="chat-file-chip"><FiPaperclip aria-hidden="true" /><span>{file.name}</span>
                  <button type="button" onClick={() => { setFile(null); if (fileInput.current) fileInput.current.value = ""; }} aria-label={t("removeAttachment")}>×</button>
                </div>}
                <div className="chat-composer-row">
                  <input ref={fileInput} className="visually-hidden" type="file" accept={ACCEPTED_MEDIA}
                    onChange={(event) => setFile(event.target.files?.[0] ?? null)} />
                  <button className="chat-attach-button" type="button" aria-label={t("attachPhotoVideo")}
                    title={t("attachPhotoVideo")} onClick={() => fileInput.current?.click()} disabled={sending}>
                    <FiImage aria-hidden="true" />
                  </button>
                  <textarea value={text} onChange={(event) => setText(event.target.value)} rows={1}
                    maxLength={2000} placeholder={t("writeMessage")} aria-label={t("writeMessage")}
                    onKeyDown={(event) => {
                      if (event.key === "Enter" && !event.shiftKey) {
                        event.preventDefault();
                        event.currentTarget.form?.requestSubmit();
                      }
                    }} />
                  <button className="chat-send-button" type="submit" disabled={sending || (!text.trim() && !file)}
                    aria-label={t("sendMessage")} title={t("sendMessage")}>
                    <FiArrowUp aria-hidden="true" />
                  </button>
                </div>
              </form>
            </>
          ) : (
            <div className="chat-first-message"><FiMessageCircle aria-hidden="true" /><h2>{t("selectChatContact")}</h2><p>{t("noChatContacts")}</p></div>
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
