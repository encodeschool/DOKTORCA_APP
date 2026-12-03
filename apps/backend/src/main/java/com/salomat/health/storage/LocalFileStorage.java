package com.salomat.health.storage;

import java.io.IOException;
import java.io.InputStream;
import java.nio.ByteBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.UUID;
import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/**
 * Saves files in a folder on this server (STORAGE_DIR) and encrypts each file with AES-256-GCM.
 * File names on disk are random UUIDs, so user-supplied names never touch the file system.
 */
@Service
public class LocalFileStorage implements FileStorage {
    private static final int IV_BYTES = 12;
    private static final int TAG_BITS = 128;

    private final Path root;
    private final SecretKeySpec key;
    private final SecureRandom random = new SecureRandom();

    public LocalFileStorage(@Value("${app.storage.dir}") String dir,
                            @Value("${app.storage.encryption-key}") String base64Key) throws IOException {
        byte[] keyBytes = Base64.getDecoder().decode(base64Key);
        if (keyBytes.length != 32) {
            throw new IllegalStateException("STORAGE_ENCRYPTION_KEY must be 32 bytes, base64 encoded "
                    + "(generate one with: openssl rand -base64 32)");
        }
        this.key = new SecretKeySpec(keyBytes, "AES");
        this.root = Path.of(dir).toAbsolutePath().normalize();
        Files.createDirectories(root);
    }

    @Override
    public String save(InputStream data) throws IOException {
        String name = UUID.randomUUID().toString();
        byte[] iv = new byte[IV_BYTES];
        random.nextBytes(iv);
        byte[] encrypted = crypt(Cipher.ENCRYPT_MODE, iv, data.readAllBytes());
        Files.write(resolve(name), ByteBuffer.allocate(IV_BYTES + encrypted.length).put(iv).put(encrypted).array());
        return name;
    }

    @Override
    public byte[] load(String name) throws IOException {
        byte[] stored = Files.readAllBytes(resolve(name));
        byte[] iv = java.util.Arrays.copyOfRange(stored, 0, IV_BYTES);
        return crypt(Cipher.DECRYPT_MODE, iv, java.util.Arrays.copyOfRange(stored, IV_BYTES, stored.length));
    }

    @Override
    public void delete(String name) throws IOException {
        Files.deleteIfExists(resolve(name));
    }

    /** Only accepts UUID keys and makes sure the result stays inside the storage folder. */
    private Path resolve(String name) {
        UUID.fromString(name);
        Path path = root.resolve(name).normalize();
        if (!path.startsWith(root)) throw new IllegalArgumentException("Invalid storage key");
        return path;
    }

    private byte[] crypt(int mode, byte[] iv, byte[] input) throws IOException {
        try {
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(mode, key, new GCMParameterSpec(TAG_BITS, iv));
            return cipher.doFinal(input);
        } catch (Exception e) {
            throw new IOException("Encryption failed", e);
        }
    }
}
