package com.salomat.health.storage;

import java.io.IOException;
import java.io.InputStream;

/**
 * Where uploaded files live. Today files are saved on local disk (LocalFileStorage).
 * If you ever need cloud storage, add another implementation of this interface.
 */
public interface FileStorage {
    /** Saves the stream and returns an opaque key to store in the database. */
    String save(InputStream data) throws IOException;

    /** Returns the original (decrypted) bytes for a key. */
    byte[] load(String key) throws IOException;

    void delete(String key) throws IOException;
}
