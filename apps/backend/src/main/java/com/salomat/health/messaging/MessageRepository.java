package com.salomat.health.messaging;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface MessageRepository extends JpaRepository<Message, UUID> {
    @Query("select m from Message m where (m.senderId = :a and m.recipientId = :b) or (m.senderId = :b and m.recipientId = :a) order by m.sentAt")
    List<Message> conversation(@Param("a") UUID a, @Param("b") UUID b);

    @Query("select distinct case when m.senderId = :u then m.recipientId else m.senderId end from Message m where m.senderId = :u or m.recipientId = :u")
    List<UUID> peersOf(@Param("u") UUID user);
}
