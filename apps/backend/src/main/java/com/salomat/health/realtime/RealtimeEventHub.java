package com.salomat.health.realtime;

import java.io.IOException;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

@Component
public class RealtimeEventHub {
    private static final Logger log = LoggerFactory.getLogger(RealtimeEventHub.class);
    private final ConcurrentHashMap<UUID, CopyOnWriteArrayList<SseEmitter>> emitters =
            new ConcurrentHashMap<>();

    public SseEmitter subscribe(UUID userId) {
        SseEmitter emitter = createEmitter();
        emitters.computeIfAbsent(userId, ignored -> new CopyOnWriteArrayList<>()).add(emitter);
        emitter.onCompletion(() -> remove(userId, emitter));
        emitter.onTimeout(() -> remove(userId, emitter));
        emitter.onError(ignored -> remove(userId, emitter));
        try {
            emitter.send(SseEmitter.event().name("connected").data("{}"));
        } catch (IOException error) {
            remove(userId, emitter);
            log.debug("Removing disconnected realtime subscriber", error);
        }
        return emitter;
    }

    public void publish(UUID userId, String eventName, Object data) {
        var listeners = emitters.get(userId);
        if (listeners == null) return;
        for (SseEmitter emitter : listeners) {
            try {
                emitter.send(SseEmitter.event().name(eventName).data(data));
            } catch (IOException | IllegalStateException error) {
                remove(userId, emitter);
                log.debug("Removing disconnected realtime subscriber", error);
            }
        }
    }

    protected SseEmitter createEmitter() {
        return new SseEmitter(0L);
    }

    public void afterCommit(Runnable action) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) {
            action.run();
            return;
        }
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCommit() {
                action.run();
            }
        });
    }

    private void remove(UUID userId, SseEmitter emitter) {
        var listeners = emitters.get(userId);
        if (listeners == null) return;
        listeners.remove(emitter);
        if (listeners.isEmpty()) emitters.remove(userId, listeners);
    }
}
