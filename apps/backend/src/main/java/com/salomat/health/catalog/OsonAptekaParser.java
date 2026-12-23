package com.salomat.health.catalog;

import java.math.BigDecimal;
import java.net.URI;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Pattern;
import org.jsoup.Jsoup;
import org.jsoup.nodes.Document;
import org.jsoup.nodes.Element;
import org.jsoup.select.Elements;
import org.springframework.stereotype.Component;

@Component
public class OsonAptekaParser {
    private static final String ORIGIN = "https://osonapteka.uz";
    private static final Pattern PRICE_CHARACTERS = Pattern.compile("[^0-9,.]");

    public List<ProductRef> parsePopularProducts(String html) {
        Document document = Jsoup.parse(html, ORIGIN);
        Map<String, ProductRef> products = new LinkedHashMap<>();
        for (Element link : document.select("a[href^=/pos-product/]")) {
            URI uri = URI.create(link.absUrl("href"));
            if (!ORIGIN.equals(uri.getScheme() + "://" + uri.getAuthority())) {
                continue;
            }
            String path = uri.getPath();
            if (path == null || !path.startsWith("/pos-product/")) {
                continue;
            }
            String sourceId = path.substring("/pos-product/".length());
            if (!sourceId.isBlank()) {
                String url = ORIGIN + path + "?region=ozbekiston-boylab";
                products.putIfAbsent(sourceId, new ProductRef(sourceId, url));
            }
        }
        return List.copyOf(products.values());
    }

    public ProductPage parseProductPage(String sourceId, String url, String html) {
        Document document = Jsoup.parse(html, url);
        String title = document.title();
        String name = title.replaceFirst("(?i)\\s+цены в аптеках.*$", "")
                .replaceFirst("(?i)\\s*\\|\\s*Osonapteka\\.uz\\s*$", "")
                .trim();
        if (name.isBlank()) {
            throw new IllegalArgumentException("Oson Apteka product page has no product title: " + url);
        }

        Element image = document.selectFirst(".product-profile__image img");
        String imageUrl = image == null ? null : nonBlank(image.absUrl("src"));
        List<Offer> offers = new ArrayList<>();
        for (Element card : document.select("article.pharmacy-card")) {
            Offer offer = parseOffer(card, url);
            if (offer != null) {
                offers.add(offer);
            }
        }
        return new ProductPage(sourceId, name, null, imageUrl, url, List.copyOf(offers));
    }

    private Offer parseOffer(Element card, String productUrl) {
        Element pharmacyLink = card.selectFirst(".pharmacy-card__name a[href^=/pos/]");
        Element priceElement = card.selectFirst(".pharmacy-card__price");
        if (pharmacyLink == null || priceElement == null) {
            return null;
        }
        String pharmacyUrl = pharmacyLink.absUrl("href");
        String pharmacyPath = URI.create(pharmacyUrl).getPath();
        String pharmacyId = pharmacyPath == null ? "" : pharmacyPath.substring("/pos/".length());
        String pharmacyName = pharmacyLink.text().trim();
        BigDecimal price = parsePrice(priceElement.text());
        if (pharmacyId.isBlank() || pharmacyName.isBlank() || price == null) {
            return null;
        }

        Elements locationLines = card.select(".pharmacy-card__location p");
        String city = locationLines.size() > 0 ? locationLines.get(0).text().trim() : null;
        String address = locationLines.size() > 1 ? removeLabel(locationLines.get(1).text(), "Адрес:", "Address:") : null;
        String landmark = locationLines.size() > 2
                ? removeLabel(locationLines.get(2).text(), "Ориентир:", "Landmark:") : null;
        Elements metadata = card.select(".pharmacy-card__meta > span");
        String openingHours = metadata.isEmpty() ? null : metadata.get(0).text().trim();
        Element image = card.selectFirst(".pharmacy-card__avatar img");

        return new Offer(pharmacyId, pharmacyName, address, city, landmark, openingHours,
                image == null ? null : nonBlank(image.absUrl("src")), pharmacyUrl,
                price, productUrl);
    }

    private BigDecimal parsePrice(String text) {
        String normalized = PRICE_CHARACTERS.matcher(text.replace("\u00a0", "").replace(" ", "")).replaceAll("");
        if (normalized.isBlank()) {
            return null;
        }
        int comma = normalized.lastIndexOf(',');
        int dot = normalized.lastIndexOf('.');
        if (comma > dot) {
            normalized = normalized.replace(".", "").replace(',', '.');
        } else {
            normalized = normalized.replace(",", "");
        }
        try {
            return new BigDecimal(normalized);
        } catch (NumberFormatException exception) {
            return null;
        }
    }

    private String removeLabel(String value, String... labels) {
        String result = value.trim();
        for (String label : labels) {
            if (result.toLowerCase(Locale.ROOT).startsWith(label.toLowerCase(Locale.ROOT))) {
                return result.substring(label.length()).trim();
            }
        }
        return result;
    }

    private String nonBlank(String value) {
        return value == null || value.isBlank() ? null : value;
    }

    public record ProductRef(String sourceId, String url) {}

    public record ProductPage(String sourceId, String name, String manufacturer, String imageUrl,
                              String sourceUrl, List<Offer> offers) {}

    public record Offer(String pharmacySourceId, String pharmacyName, String address, String city,
                        String landmark, String openingHours, String imageUrl, String pharmacyUrl,
                        BigDecimal price, String sourceUrl) {}
}
