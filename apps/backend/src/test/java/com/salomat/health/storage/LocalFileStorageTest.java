package com.salomat.health.storage;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;

import java.io.ByteArrayInputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.SecureRandom;
import java.util.Base64;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

class LocalFileStorageTest {
    @Test
    void savesEncryptedAndReadsBack(@TempDir Path dir) throws Exception {
        byte[] key = new byte[32];
        new SecureRandom().nextBytes(key);
        var storage = new LocalFileStorage(dir.toString(), Base64.getEncoder().encodeToString(key));
        byte[] original = "blood test result".getBytes();

        String name = storage.save(new ByteArrayInputStream(original));

        assertFalse(new String(Files.readAllBytes(dir.resolve(name))).contains("blood test"));  // encrypted on disk
        assertArrayEquals(original, storage.load(name));
    }
}
