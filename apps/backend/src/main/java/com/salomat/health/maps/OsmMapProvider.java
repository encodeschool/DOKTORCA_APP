package com.salomat.health.maps;

import com.fasterxml.jackson.databind.JsonNode;
import com.salomat.health.common.BusinessException;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.function.Supplier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.web.client.RestClient;

/**
 * OpenStreetMap services:
 *  - Nominatim (geocoding): https://nominatim.org  (policy: max 1 request/second, User-Agent required)
 *  - Overpass API (live place search): https://overpass-api.de
 * Results are cached for an hour to stay within the public servers' usage policies.
 * For heavy production traffic, host your own Nominatim/Overpass or use a paid OSM provider.
 */
@Service
@ConditionalOnProperty(name = "app.maps.provider", havingValue = "osm", matchIfMissing = true)
public class OsmMapProvider implements MapProvider {
    private static final long CACHE_MILLIS = 3_600_000;
    private static final Map<String, String> OVERPASS_FILTERS = Map.of(
            "PHARMACY", "[\"amenity\"=\"pharmacy\"]",
            "HOSPITAL", "[\"amenity\"=\"hospital\"]",
            "CLINIC", "[\"amenity\"~\"clinic|doctors\"]",
            "LABORATORY", "[\"healthcare\"=\"laboratory\"]");

    private record Cached(long at, Object value) {}

    private final RestClient nominatim;
    private final RestClient overpass;
    private final Map<String, Cached> cache = new ConcurrentHashMap<>();
    private long lastNominatimCall;

    public OsmMapProvider(@Value("${app.maps.nominatim-url}") String nominatimUrl,
                          @Value("${app.maps.overpass-url}") String overpassUrl,
                          @Value("${app.maps.user-agent}") String userAgent) {
        this.nominatim = RestClient.builder().baseUrl(nominatimUrl).defaultHeader("User-Agent", userAgent).build();
        this.overpass = RestClient.builder().baseUrl(overpassUrl).defaultHeader("User-Agent", userAgent).build();
    }

    @Override
    public List<GeoResult> geocode(String query) {
        return cached("geo:" + query.toLowerCase(), () -> {
            JsonNode body = nominatimGet("/search?format=jsonv2&limit=5&q={q}", query);
            List<GeoResult> out = new ArrayList<>();
            body.forEach(n -> out.add(new GeoResult(n.path("display_name").asText(),
                    n.path("lat").asDouble(), n.path("lon").asDouble())));
            return out;
        });
    }

    @Override
    public GeoResult reverse(double lat, double lon) {
        return cached("rev:" + Math.round(lat * 1e4) + "," + Math.round(lon * 1e4), () -> {
            JsonNode n = nominatimGet("/reverse?format=jsonv2&lat={lat}&lon={lon}", lat, lon);
            return new GeoResult(n.path("display_name").asText("Unknown place"), lat, lon);
        });
    }

    @Override
    public List<PlaceHit> discover(double lat, double lon, int radiusMeters, String type) {
        String filter = OVERPASS_FILTERS.get(type.toUpperCase());
        if (filter == null) {
            throw new BusinessException(HttpStatus.BAD_REQUEST, "INVALID_TYPE", "Type must be PHARMACY, HOSPITAL, CLINIC or LABORATORY");
        }
        int radius = Math.min(Math.max(radiusMeters, 200), 10_000);
        return cached("disc:" + type + ":" + Math.round(lat * 100) + "," + Math.round(lon * 100) + ":" + radius, () -> {
            String ql = "[out:json][timeout:20];nwr(around:" + radius + "," + lat + "," + lon + ")" + filter + ";out center 40;";
            var form = new LinkedMultiValueMap<String, String>();
            form.add("data", ql);
            JsonNode body;
            try {
                body = overpass.post().uri("").contentType(MediaType.APPLICATION_FORM_URLENCODED).body(form)
                        .retrieve().body(JsonNode.class);
            } catch (RuntimeException e) {
                throw new BusinessException(HttpStatus.SERVICE_UNAVAILABLE, "MAP_UNAVAILABLE", "Map service is not reachable");
            }
            List<PlaceHit> hits = new ArrayList<>();
            for (JsonNode e : body.path("elements")) {
                double plat = e.has("lat") ? e.path("lat").asDouble() : e.path("center").path("lat").asDouble();
                double plon = e.has("lon") ? e.path("lon").asDouble() : e.path("center").path("lon").asDouble();
                JsonNode tags = e.path("tags");
                String name = tags.path("name").asText("");
                if (name.isEmpty()) continue;
                String address = (tags.path("addr:street").asText("") + " " + tags.path("addr:housenumber").asText("")).trim();
                hits.add(new PlaceHit(name, type.toUpperCase(), address, tags.path("phone").asText(null),
                        tags.path("opening_hours").asText(null), plat, plon, haversineKm(lat, lon, plat, plon)));
            }
            hits.sort(Comparator.comparingDouble(PlaceHit::distanceKm));
            return hits;
        });
    }

    /** Nominatim allows one request per second, so calls are spaced out. */
    private synchronized JsonNode nominatimGet(String uriTemplate, Object... vars) {
        try {
            long wait = 1100 - (System.currentTimeMillis() - lastNominatimCall);
            if (wait > 0) Thread.sleep(wait);
            lastNominatimCall = System.currentTimeMillis();
            return nominatim.get().uri(uriTemplate, vars).retrieve().body(JsonNode.class);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new BusinessException(HttpStatus.SERVICE_UNAVAILABLE, "MAP_UNAVAILABLE", "Map service interrupted");
        } catch (RuntimeException e) {
            throw new BusinessException(HttpStatus.SERVICE_UNAVAILABLE, "MAP_UNAVAILABLE", "Map service is not reachable");
        }
    }

    @SuppressWarnings("unchecked")
    private <T> T cached(String key, Supplier<T> loader) {
        Cached hit = cache.get(key);
        if (hit != null && System.currentTimeMillis() - hit.at() < CACHE_MILLIS) return (T) hit.value();
        T value = loader.get();
        cache.put(key, new Cached(System.currentTimeMillis(), value));
        return value;
    }

    private static double haversineKm(double lat1, double lon1, double lat2, double lon2) {
        double dLat = Math.toRadians(lat2 - lat1), dLon = Math.toRadians(lon2 - lon1);
        double a = Math.sin(dLat / 2) * Math.sin(dLat / 2)
                + Math.cos(Math.toRadians(lat1)) * Math.cos(Math.toRadians(lat2)) * Math.sin(dLon / 2) * Math.sin(dLon / 2);
        return 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    }
}
