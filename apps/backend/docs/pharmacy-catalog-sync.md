# Pharmacy catalog sync

The catalog is stored separately from map locations:

- `pharmacy_catalog_products` keeps source-specific product identifiers.
- `pharmacy_catalog_pharmacies` stores the source pharmacy and its published hours/address.
- `pharmacy_catalog_offers` stores the latest observed price and source URL.
- `pharmacy_catalog_sync_state` exposes the last sync result.

The Oson Apteka adapter reads its public `/popular-products` and `/pos-product/...`
pages. It only requests those pages, checks at most 20 popular products per run,
and waits one second between product requests. Products without published offers
are skipped so they do not stop the rest of the batch. It does not crawl the full catalog.
The local Docker Compose stack enables it by default; set
`OSON_APTEKA_SYNC_ENABLED=false` to disable it. Direct application and production
configuration keep it off unless explicitly enabled. The default schedule is
every six hours. Set `OSON_APTEKA_MAX_PRODUCTS`,
`OSON_APTEKA_DELAY_MILLIS`, and `PHARMACY_CATALOG_SYNC_INTERVAL` to tune it.

The offer API is `GET /api/v1/pharmacy-catalog?query=...&placeId=...`; only offers
seen in the last 24 hours are returned. `GET /api/v1/pharmacy-catalog/sync-status`
reports importer status. A source pharmacy is associated with an existing
`places` record only when pharmacy name and address both match exactly; unmatched
records remain independently addressable instead of being assigned to a nearby
but potentially incorrect place.

Arzon Apteka is not polled. Its public catalog page does not render product
records in the server response, and its `robots.txt` disallows `/api/`. A
vendor-approved API or data export is required before implementing a compliant
Arzon adapter; the importer must not call that blocked path.
